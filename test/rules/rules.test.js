// Firestore security rules tests for Kinbo, run against the emulator:
//   cd test/rules && npm ci && npm test
// Every write goes through client.js, which mirrors the app's real batches.
import { after, before, beforeEach, describe, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  addDoc,
  arrayRemove,
  arrayUnion,
  collection,
  deleteField,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';
import * as app from './client.js';

const ALICE = { uid: 'alice', name: 'Alice' }; // list owner
const BOB = { uid: 'bob', name: 'Bob' }; // editor
const CAROL = { uid: 'carol', name: 'Carol' }; // viewer
const DAVE = { uid: 'dave', name: 'Dave' }; // outsider

let env;
const db = (user) => env.authenticatedContext(user.uid).firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-kinbo',
    firestore: { rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(() => env.cleanup());
beforeEach(() => env.clearFirestore());

// ---------------------------------------------------------------- helpers

/** The list as a member's app would see it right now. */
async function view(listId, user = ALICE) {
  const d = (await getDoc(doc(db(user), 'shoppingLists', listId))).data();
  return { id: listId, name: d.name, memberIds: d.memberIds, ownerId: d.ownerId, inviteEpoch: d.inviteEpoch ?? 0 };
}

/** An item as the app would see it (Timestamp → Date like the Dart model). */
async function item(listId, productId, user = ALICE) {
  const d = (await getDoc(doc(db(user), 'shoppingLists', listId, 'products', productId))).data();
  return { id: productId, ...d, purchasedAt: d.purchasedAt ? d.purchasedAt.toDate() : undefined };
}

/** Alice's list with Bob as editor and Carol as viewer, joined by invite. */
async function sharedList(id = 'L1') {
  await assertSucceeds(app.createList(db(ALICE), ALICE, id, 'Weekly'));
  let list = await view(id);
  await assertSucceeds(app.createInvite(db(ALICE), ALICE, list, 'EDITCODE', 'editor'));
  await assertSucceeds(app.createInvite(db(ALICE), ALICE, list, 'VIEWCODE', 'viewer'));
  await assertSucceeds(app.join(db(BOB), BOB, 'EDITCODE'));
  await assertSucceeds(app.join(db(CAROL), CAROL, 'VIEWCODE'));
  return view(id);
}

async function listWithItem(price = 100) {
  const list = await sharedList();
  await assertSucceeds(app.addProduct(db(ALICE), ALICE, list, 'P1', { name: 'চাল', estimatedPrice: price, categoryId: 'grocery', unit: 'kg', quantity: 2 }));
  return list;
}

/** Writes directly, as an attacker's own client could. */
const raw = (user) => db(user);

// ---------------------------------------------------------------- allowed

describe('allowed: lists', () => {
  test('create, rename, archive, restore', async () => {
    await assertSucceeds(app.createList(db(ALICE), ALICE, 'L1', 'Weekly'));
    const list = await view('L1');
    await assertSucceeds(app.renameList(db(ALICE), ALICE, list, 'সাপ্তাহিক বাজার'));
    await assertSucceeds(app.setArchived(db(ALICE), ALICE, list, true));
    await assertSucceeds(app.setArchived(db(ALICE), ALICE, list, false));
  });

  test('create a list from a ready-made list, in one write', async () => {
    const items = [
      { name: 'চাল', quantity: 10, unit: 'kg', categoryId: 'grocery' },
      { name: 'ডিম', quantity: 3, unit: 'hali', categoryId: 'dairy_eggs' },
      { name: 'দুধ', quantity: 2, unit: 'l', categoryId: 'dairy_eggs' },
    ];
    await assertSucceeds(app.createListWithItems(db(ALICE), ALICE, 'T1', 'মাসের বাজার', items));
    const list = (await getDoc(doc(db(ALICE), 'shoppingLists', 'T1'))).data();
    assert.equal(list.itemCount, 3);
    const products = await getDocs(collection(db(ALICE), 'shoppingLists', 'T1', 'products'));
    assert.equal(products.size, 3);
  });

  const many = (n) => Array.from({ length: n }, (_, i) => ({ name: `পণ্য ${i + 1}`, quantity: 1, unit: 'kg', categoryId: 'grocery' }));

  test('a big ready-made list (17 items) is created in batches', async () => {
    await assertSucceeds(app.createListWithItems(db(ALICE), ALICE, 'T3', 'মাসের বাজার', many(17)));
    const products = await getDocs(collection(db(ALICE), 'shoppingLists', 'T3', 'products'));
    assert.equal(products.size, 17);
  });

  test('a list with 30 items is duplicated and deleted', async () => {
    await assertSucceeds(app.createListWithItems(db(ALICE), ALICE, 'T4', 'বড় লিস্ট', many(30)));
    const list = await view('T4');
    await assertSucceeds(app.duplicateList(db(ALICE), ALICE, list, 'T5', 'বড় লিস্ট (কপি)'));
    assert.equal((await getDocs(collection(db(ALICE), 'shoppingLists', 'T5', 'products'))).size, 30);
    await assertSucceeds(app.deleteList(db(ALICE), list));
    assert.equal((await getDoc(doc(db(ALICE), 'shoppingLists', 'T5'))).exists(), true);
  });

  test('adding and buying remember the item for the person only', async () => {
    const list = await listWithItem(120);
    const mine = await getDoc(doc(db(ALICE), 'users', 'alice', 'itemMemory', encodeURIComponent('চাল')));
    assert.equal(mine.exists(), true);
    await assertFails(getDoc(doc(db(BOB), 'users', 'alice', 'itemMemory', encodeURIComponent('চাল'))));
    await assertFails(setDoc(doc(db(BOB), 'users', 'alice', 'itemMemory', 'x'), { name: 'x' }));
    assert.ok(list);
  });

  test('a ready-made list cannot be created for someone else', async () => {
    await assertFails(app.createListWithItems(db(BOB), ALICE, 'T2', 'মাসের বাজার', [
      { name: 'চাল', quantity: 1, unit: 'kg', categoryId: 'grocery' },
    ]));
  });

  test('editor renames and archives', async () => {
    const list = await sharedList();
    await assertSucceeds(app.renameList(db(BOB), BOB, list, 'New name'));
    await assertSucceeds(app.setArchived(db(BOB), BOB, list, true));
  });

  test('duplicate a list with items (any member)', async () => {
    const list = await listWithItem();
    await assertSucceeds(app.duplicateList(db(ALICE), ALICE, list, 'L2', 'Weekly (copy)'));
    await assertSucceeds(app.duplicateList(db(CAROL), CAROL, list, 'L3', 'Weekly (copy)'));
  });

  test('owner deletes a shared list with items, bought items and activity', async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(BOB), BOB, list, await item('L1', 'P1')));
    await assertSucceeds(app.deleteList(db(ALICE), await view('L1')));
  });
});

describe('allowed: items', () => {
  test('owner and editor add items', async () => {
    const list = await listWithItem();
    await assertSucceeds(app.addProduct(db(BOB), BOB, list, 'P2', { name: 'ডিম', estimatedPrice: 50 }));
  });

  test('editor edits an item that is not bought', async () => {
    const list = await listWithItem();
    const p = await item('L1', 'P1');
    await assertSucceeds(app.updateProduct(db(BOB), BOB, list, p, { name: 'মিনিকেট চাল', quantity: 5, unit: 'kg', categoryId: 'grocery', estimatedPrice: 420 }));
  });

  test('buy, then the buyer undoes it', async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(BOB), BOB, list, await item('L1', 'P1')));
    await assertSucceeds(app.undoBuy(db(BOB), BOB, list, await item('L1', 'P1')));
    // and it can be bought again afterwards
    await assertSucceeds(app.buy(db(ALICE), ALICE, list, await item('L1', 'P1')));
  });

  test('buyer changes the price and category of a bought item', async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(BOB), BOB, list, await item('L1', 'P1')));
    const p = await item('L1', 'P1');
    await assertSucceeds(app.updateProduct(db(BOB), BOB, list, p, { name: p.name, quantity: 2, unit: 'kg', categoryId: 'other', estimatedPrice: 100 }, 130));
  });

  test("non-buyer edits only name, quantity, unit and note of someone else's bought item", async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(BOB), BOB, list, await item('L1', 'P1')));
    const p = await item('L1', 'P1');
    // The app sends the buyer's price and category back unchanged.
    await assertSucceeds(
      app.updateProduct(db(ALICE), ALICE, list, p, { name: 'নাজিরশাইল চাল', quantity: 3, unit: 'kg', note: 'বড় বস্তা', categoryId: 'fruits', estimatedPrice: 999 }, 999),
    );
  });

  test('editor removes an item that is not bought; buyer removes a bought item', async () => {
    const list = await listWithItem();
    await assertSucceeds(app.addProduct(db(BOB), BOB, list, 'P2', { name: 'ডিম', estimatedPrice: 50 }));
    await assertSucceeds(app.removeProduct(db(BOB), BOB, list, await item('L1', 'P2')));
    await assertSucceeds(app.buy(db(BOB), BOB, list, await item('L1', 'P1')));
    await assertSucceeds(app.removeProduct(db(BOB), BOB, list, await item('L1', 'P1')));
  });

  test("owner removes an item bought by someone else (e.g. who has left)", async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(BOB), BOB, list, await item('L1', 'P1')));
    await assertSucceeds(app.removeProduct(db(ALICE), ALICE, list, await item('L1', 'P1')));
  });
});

describe('allowed: members', () => {
  test('join with a code, as editor and viewer', async () => {
    const list = await sharedList();
    expectMembers(list, ['alice', 'bob', 'carol']);
  });

  test('editor and viewer leave', async () => {
    const list = await sharedList();
    await assertSucceeds(app.leave(db(BOB), BOB, list));
    await assertSucceeds(app.leave(db(CAROL), CAROL, await view('L1')));
  });

  test('owner changes roles and removes a member', async () => {
    const list = await sharedList();
    await assertSucceeds(app.setRole(db(ALICE), list, 'carol', 'editor'));
    await assertSucceeds(app.setRole(db(ALICE), list, 'bob', 'viewer'));
    await assertSucceeds(app.removeMember(db(ALICE), list, 'bob'));
  });

  test('every member shows and removes their own photo; the owner removes a member with theirs', async () => {
    const list = await sharedList();
    await assertSucceeds(app.setMyPhoto(db(ALICE), ALICE, list, 'https://example.com/a.jpg'));
    await assertSucceeds(app.setMyPhoto(db(BOB), BOB, list, 'https://example.com/b.jpg'));
    await assertSucceeds(app.setMyPhoto(db(CAROL), CAROL, list, 'https://example.com/c.jpg'));
    await assertSucceeds(app.setMyPhoto(db(CAROL), CAROL, list, null));
    await assertSucceeds(app.setMyPhoto(db(BOB), BOB, list, null));
    await assertSucceeds(app.leave(db(BOB), BOB, list));
    await assertSucceeds(app.removeMember(db(ALICE), await view('L1'), 'carol'));
  });

  test('owner hands the list over when deleting the account', async () => {
    const list = await sharedList();
    await assertSucceeds(app.handOver(db(ALICE), ALICE, list, 'bob'));
    const after = await view('L1', BOB);
    if (after.ownerId !== 'bob' || after.memberIds.includes('alice')) throw new Error('hand-over did not apply');
  });
});

function expectMembers(list, ids) {
  if (JSON.stringify([...list.memberIds].sort()) !== JSON.stringify([...ids].sort())) {
    throw new Error(`members ${list.memberIds} != ${ids}`);
  }
}

// ---------------------------------------------------------------- denied

describe('picture requests', () => {
  test('anyone signed in may ask for a picture, as themselves; nobody reads them', async () => {
    await assertSucceeds(addDoc(collection(db(BOB), 'iconRequests'), { name: 'ঝাড়ু', uid: 'bob', createdAt: serverTimestamp() }));
    await assertFails(addDoc(collection(db(BOB), 'iconRequests'), { name: 'ঝাড়ু', uid: 'alice', createdAt: serverTimestamp() }));
    await assertFails(addDoc(collection(db(BOB), 'iconRequests'), { name: '', uid: 'bob' }));
    await assertFails(addDoc(collection(db(BOB), 'iconRequests'), { name: 'x', uid: 'bob', extra: true }));
    await assertFails(getDocs(collection(db(BOB), 'iconRequests')));
  });
});

describe('denied: member photos', () => {
  test("nobody sets or removes someone else's photo", async () => {
    const list = await sharedList();
    await assertSucceeds(app.setMyPhoto(db(ALICE), ALICE, list, 'https://example.com/a.jpg'));
    await assertFails(updateDoc(doc(raw(BOB), 'shoppingLists', 'L1'), { 'memberPhotos.alice': 'https://evil.example/x.jpg' }));
    await assertFails(updateDoc(doc(raw(BOB), 'shoppingLists', 'L1'), { 'memberPhotos.alice': deleteField() }));
    await assertFails(updateDoc(doc(raw(BOB), 'shoppingLists', 'L1'), { 'memberPhotos.carol': 'https://evil.example/x.jpg' }));
  });

  test('a photo goes with nothing else, is a https link, and only from a member', async () => {
    const list = await sharedList();
    await assertFails(updateDoc(doc(raw(BOB), 'shoppingLists', 'L1'), { 'memberPhotos.bob': 'javascript:alert(1)' }));
    await assertFails(updateDoc(doc(raw(BOB), 'shoppingLists', 'L1'), { 'memberPhotos.bob': 'https://example.com/b.jpg', 'roles.bob': 'owner' }));
    await assertFails(updateDoc(doc(raw(CAROL), 'shoppingLists', 'L1'), { 'memberPhotos.carol': 'https://example.com/c.jpg', name: 'x' }));
    await assertFails(app.setMyPhoto(db(DAVE), DAVE, list, 'https://example.com/d.jpg'));
  });
});

describe('denied: issue 1 — leaving cannot raise anyone\'s role', () => {
  test('viewer leaves and sets own role to owner', async () => {
    const list = await sharedList();
    await assertFails(
      updateDoc(doc(raw(CAROL), 'shoppingLists', list.id), {
        memberIds: arrayRemove('carol'),
        'roles.carol': 'owner',
        'memberNames.carol': deleteField(),
      }),
    );
  });

  test('viewer leaves and changes another member\'s role', async () => {
    const list = await sharedList();
    await assertFails(
      updateDoc(doc(raw(CAROL), 'shoppingLists', list.id), {
        memberIds: arrayRemove('carol'),
        'roles.carol': deleteField(),
        'memberNames.carol': deleteField(),
        'roles.bob': 'viewer',
      }),
    );
  });

  test('a role left behind without membership grants nothing', async () => {
    await sharedList();
    // Simulate a list damaged by the old rules: Dave has a role but is not a member.
    await env.withSecurityRulesDisabled((ctx) => updateDoc(doc(ctx.firestore(), 'shoppingLists', 'L1'), { 'roles.dave': 'owner' }));
    await assertFails(getDocs(collection(raw(DAVE), 'shoppingLists', 'L1', 'products')));
    await assertFails(updateDoc(doc(raw(DAVE), 'shoppingLists', 'L1'), { name: 'pwned' }));
    await assertFails(
      setDoc(doc(raw(DAVE), 'shoppingLists', 'L1', 'products', 'X'), { name: 'x', isPurchased: false }),
    );
  });

  test('outsider cannot read a list', async () => {
    await sharedList();
    await assertFails(getDoc(doc(raw(DAVE), 'shoppingLists', 'L1')));
  });
});

/** A join written by hand: joins proof + list update with extra fields. */
async function rawJoin(user, listId, code, listFields) {
  const d = raw(user);
  const batch = writeBatch(d);
  batch.set(doc(d, 'shoppingLists', listId, 'joins', user.uid), { code });
  batch.update(doc(d, 'shoppingLists', listId), {
    memberIds: arrayUnion(user.uid),
    [`memberNames.${user.uid}`]: user.name,
    ...listFields,
  });
  return batch.commit();
}

describe('denied: issue 2 — joining touches only your own membership', () => {
  test('joiner changes the owner\'s role', async () => {
    await sharedList();
    await assertFails(rawJoin(DAVE, 'L1', 'EDITCODE', { 'roles.dave': 'editor', 'roles.alice': 'viewer' }));
  });

  test('joiner removes another member\'s role', async () => {
    await sharedList();
    await assertFails(rawJoin(DAVE, 'L1', 'EDITCODE', { 'roles.dave': 'editor', 'roles.bob': deleteField() }));
  });

  test('joiner makes themselves owner, or takes a higher role than the code', async () => {
    await sharedList();
    await assertFails(rawJoin(DAVE, 'L1', 'EDITCODE', { 'roles.dave': 'owner' }));
    await assertFails(rawJoin(DAVE, 'L1', 'VIEWCODE', { 'roles.dave': 'editor' }));
  });

  test('expired code, or a code for another list', async () => {
    await sharedList();
    await assertSucceeds(app.createList(db(ALICE), ALICE, 'L2', 'Other'));
    const old = await view('L1');
    await assertSucceeds(app.createInvite(db(ALICE), ALICE, old, 'OLDCODE1', 'editor', new Date(Date.now() - 1000)));
    await assertFails(app.join(db(DAVE), DAVE, 'OLDCODE1'));
    await assertFails(rawJoin(DAVE, 'L2', 'EDITCODE', { 'roles.dave': 'editor' })); // code belongs to L1
  });
});

describe('issue 8 — invite codes', () => {
  test('the old way (code written on the list, no joins proof) is refused', async () => {
    await sharedList();
    await assertFails(
      updateDoc(doc(raw(DAVE), 'shoppingLists', 'L1'), {
        memberIds: arrayUnion('dave'),
        'roles.dave': 'editor',
        'memberNames.dave': 'Dave',
        joinCode: 'EDITCODE',
      }),
    );
  });

  test('members cannot read the code someone used; the joiner can', async () => {
    await sharedList();
    await assertSucceeds(getDoc(doc(raw(BOB), 'shoppingLists', 'L1', 'joins', 'bob')));
    await assertFails(getDoc(doc(raw(CAROL), 'shoppingLists', 'L1', 'joins', 'bob')));
    await assertFails(getDoc(doc(raw(ALICE), 'shoppingLists', 'L1', 'joins', 'bob')));
    await assertFails(getDocs(collection(raw(CAROL), 'shoppingLists', 'L1', 'joins')));
  });

  test('a joins proof cannot be written for someone else', async () => {
    await sharedList();
    await assertFails(setDoc(doc(raw(DAVE), 'shoppingLists', 'L1', 'joins', 'eve'), { code: 'EDITCODE' }));
  });

  test('a removed member cannot rejoin with an old code', async () => {
    const list = await sharedList();
    await assertSucceeds(app.removeMember(db(ALICE), list, 'bob'));
    await assertFails(app.join(db(BOB), BOB, 'EDITCODE'));
  });

  test('revoking stops old codes; a new code works', async () => {
    const list = await sharedList();
    await assertSucceeds(app.revokeInvites(db(ALICE), list));
    await assertFails(app.join(db(DAVE), DAVE, 'EDITCODE'));
    const after = await view('L1');
    await assertSucceeds(app.createInvite(db(ALICE), ALICE, after, 'NEWCODE1', 'editor'));
    await assertSucceeds(app.join(db(DAVE), DAVE, 'NEWCODE1'));
  });

  test('a viewer who leaves can only come back as a viewer with their old code', async () => {
    const list = await sharedList();
    await assertSucceeds(app.leave(db(CAROL), CAROL, list));
    await assertFails(rawJoin(CAROL, 'L1', 'VIEWCODE', { 'roles.carol': 'editor' }));
    await assertSucceeds(app.join(db(CAROL), CAROL, 'VIEWCODE'));
  });

  test('only the owner revokes codes or creates them', async () => {
    const list = await sharedList();
    await assertFails(app.revokeInvites(db(BOB), list));
    await assertFails(updateDoc(doc(raw(BOB), 'shoppingLists', 'L1'), { inviteEpoch: 0 }));
    await assertFails(app.createInvite(db(BOB), BOB, list, 'BOBCODE1', 'editor'));
  });

  test('invites must have a sane role and expiry', async () => {
    const list = await sharedList();
    await assertFails(app.createInvite(db(ALICE), ALICE, list, 'BADROLE1', 'owner'));
  });

  test('legacy joinCode: owner removes it, an editor cannot', async () => {
    const list = await sharedList();
    await env.withSecurityRulesDisabled((ctx) => updateDoc(doc(ctx.firestore(), 'shoppingLists', 'L1'), { joinCode: 'EDITCODE' }));
    await assertFails(app.removeLegacyJoinCode(db(BOB), list));
    await assertSucceeds(app.removeLegacyJoinCode(db(ALICE), list));
  });

  test('codes made before epochs existed still work until revoked', async () => {
    const list = await sharedList();
    // Older APKs write invites without an epoch.
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), 'invites', 'LEGACY01'), {
        listId: 'L1', listName: 'Weekly', role: 'editor', createdBy: 'alice', expiresAt: new Date(Date.now() + 864e5),
      }),
    );
    await assertSucceeds(app.join(db(DAVE), DAVE, 'LEGACY01'));
    await assertSucceeds(app.revokeInvites(db(ALICE), await view('L1')));
    await assertSucceeds(app.leave(db(DAVE), DAVE, await view('L1')));
    await assertFails(app.join(db(DAVE), DAVE, 'LEGACY01'));
    void list;
  });
});

describe('denied: issue 3 — expenses belong to the buyer', () => {
  test("co-member overwrites the buyer's expense", async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(ALICE), ALICE, list, await item('L1', 'P1')));
    await assertFails(
      setDoc(doc(raw(BOB), 'expenses', 'L1_P1'), { listId: 'L1', productId: 'P1', payerId: 'bob', amount: 0, categoryId: 'grocery', month: '2026-12' }),
    );
    await assertFails(updateDoc(doc(raw(BOB), 'expenses', 'L1_P1'), { amount: 1 }));
  });

  test("co-member pre-creates another buyer's expense id", async () => {
    await listWithItem();
    // Bob reserves the id before anyone buys P1...
    await assertFails(
      setDoc(doc(raw(BOB), 'expenses', 'L1_P1'), { listId: 'L1', productId: 'P1', payerId: 'bob', amount: 0, categoryId: 'grocery', month: '2026-12' }),
    );
    // ...or under a made-up id, or in Alice's name.
    await assertFails(setDoc(doc(raw(BOB), 'expenses', 'anything'), { listId: 'L1', productId: 'P1', payerId: 'bob', amount: 5 }));
    await assertFails(setDoc(doc(raw(BOB), 'expenses', 'L1_P1'), { listId: 'L1', productId: 'P1', payerId: 'alice', amount: 5 }));
  });

  test("co-member reads or deletes the buyer's expense", async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(ALICE), ALICE, list, await item('L1', 'P1')));
    const bob = raw(BOB);
    await assertFails(getDoc(doc(bob, 'expenses', 'L1_P1')));
    const batch = writeBatch(bob);
    batch.delete(doc(bob, 'expenses', 'L1_P1'));
    await assertFails(batch.commit());
  });
});

describe('denied: issue 4 — only the buyer undoes or reprices', () => {
  test("non-buyer undoes someone else's purchase (app's undo batch)", async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(ALICE), ALICE, list, await item('L1', 'P1')));
    await assertFails(app.undoBuy(db(BOB), BOB, list, await item('L1', 'P1')));
  });

  test("non-buyer flips isPurchased, price, or category directly", async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(ALICE), ALICE, list, await item('L1', 'P1')));
    const ref = doc(raw(BOB), 'shoppingLists', list.id, 'products', 'P1');
    await assertFails(updateDoc(ref, { isPurchased: false, purchasedBy: deleteField() }));
    await assertFails(updateDoc(ref, { actualPrice: 1 }));
    await assertFails(updateDoc(ref, { estimatedPrice: 1 }));
    await assertFails(updateDoc(ref, { categoryId: 'fruits' }));
    await assertFails(updateDoc(ref, { purchasedBy: 'bob' }));
  });

  test('buyer cannot rewrite who bought it or when', async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(ALICE), ALICE, list, await item('L1', 'P1')));
    const ref = doc(raw(ALICE), 'shoppingLists', list.id, 'products', 'P1');
    await assertFails(updateDoc(ref, { purchasedBy: 'bob' }));
  });

  test('an item cannot be created as already bought', async () => {
    await listWithItem();
    await assertFails(
      setDoc(doc(raw(BOB), 'shoppingLists', 'L1', 'products', 'P9'), { name: 'x', isPurchased: true, purchasedBy: 'bob' }),
    );
  });

  test('editor cannot delete an item someone else bought', async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(ALICE), ALICE, list, await item('L1', 'P1')));
    await assertFails(app.removeProduct(db(BOB), BOB, list, await item('L1', 'P1')));
  });
});

describe('denied: buying what is already bought (stops double counting)', () => {
  test('second buyer is rejected', async () => {
    const list = await listWithItem();
    const before = await item('L1', 'P1');
    await assertSucceeds(app.buy(db(ALICE), ALICE, list, before));
    // Bob's phone still shows the item as not bought (e.g. offline).
    await assertFails(app.buy(db(BOB), BOB, list, before));
  });
});

describe('denied: viewers and outsiders', () => {
  test('viewer cannot add, edit, buy or rename', async () => {
    const list = await listWithItem();
    await assertFails(app.addProduct(db(CAROL), CAROL, list, 'P2', { name: 'ডিম' }));
    await assertFails(app.buy(db(CAROL), CAROL, list, await item('L1', 'P1')));
    await assertFails(app.renameList(db(CAROL), CAROL, list, 'x'));
  });

  test('editor cannot change roles, remove members or delete the list', async () => {
    const list = await sharedList();
    await assertFails(app.setRole(db(BOB), list, 'carol', 'editor'));
    await assertFails(app.removeMember(db(BOB), list, 'carol'));
    await assertFails(app.deleteList(db(BOB), list));
  });

  test('a non-owner cannot hand the list over to themselves', async () => {
    const list = await sharedList();
    await assertFails(app.handOver(db(BOB), BOB, list, 'bob'));
  });
});

describe('activity feed', () => {
  test('members read the feed with the app\'s query; outsiders do not', async () => {
    const list = await listWithItem();
    await assertSucceeds(getDocs(query(collection(db(BOB), 'shoppingLists', list.id, 'activities'), where('memberIds', 'array-contains', 'bob'))));
    // Without the memberIds filter the query cannot be proven safe.
    await assertFails(getDocs(collection(db(DAVE), 'shoppingLists', list.id, 'activities')));
    await assertFails(getDocs(collection(db(BOB), 'shoppingLists', list.id, 'activities')));
  });
});

describe('issue 5 — a stale member list only loses the activity entry', () => {
  test('item added from a phone that has not seen a new member yet', async () => {
    await assertSucceeds(app.createList(db(ALICE), ALICE, 'L1', 'Weekly'));
    const stale = await view('L1'); // Alice's phone: only [alice]
    await assertSucceeds(app.createInvite(db(ALICE), ALICE, stale, 'EDITCODE', 'editor'));
    await assertSucceeds(app.join(db(BOB), BOB, 'EDITCODE'));
    // The item and the totals still go through...
    await assertSucceeds(app.addProduct(db(ALICE), ALICE, stale, 'P1', { name: 'ডিম', estimatedPrice: 50 }));
    const p = await getDoc(doc(db(ALICE), 'shoppingLists', 'L1', 'products', 'P1'));
    if (!p.exists()) throw new Error('item was lost');
    // ...while the separately written activity with stale memberIds is refused.
    await assertFails(app.logActivity(db(ALICE), stale, ALICE, 'added', 'ডিম'));
  });

  test('activity fields must have the right types', async () => {
    const list = await sharedList();
    const bad = (fields) =>
      setDoc(doc(collection(raw(BOB), 'shoppingLists', 'L1', 'activities')), {
        type: 'added', actorId: 'bob', actorName: 'Bob', productName: 'x', listId: 'L1', listName: 'Weekly',
        memberIds: list.memberIds, ...fields,
      });
    await assertSucceeds(bad({}));
    await assertFails(bad({ type: 7 }));
    await assertFails(bad({ actorName: { evil: true } }));
    await assertFails(bad({ productName: 'x'.repeat(500) }));
    await assertFails(bad({ extra: 'field' }));
  });
});

describe('issue 7 — purchase month', () => {
  test('buying stores the month; buyer cannot change it later', async () => {
    const list = await listWithItem();
    await assertSucceeds(app.buy(db(BOB), BOB, list, await item('L1', 'P1')));
    const p = await item('L1', 'P1');
    if (p.purchaseMonth !== app.monthKey(new Date())) throw new Error(`purchaseMonth=${p.purchaseMonth}`);
    await assertFails(updateDoc(doc(raw(BOB), 'shoppingLists', 'L1', 'products', 'P1'), { purchaseMonth: '2020-01' }));
    await assertFails(updateDoc(doc(raw(ALICE), 'shoppingLists', 'L1', 'products', 'P1'), { purchaseMonth: '2020-01' }));
  });

  test('a malformed month is refused when buying', async () => {
    const list = await listWithItem();
    const ref = doc(raw(BOB), 'shoppingLists', list.id, 'products', 'P1');
    await assertFails(updateDoc(ref, { isPurchased: true, purchasedBy: 'bob', purchaseMonth: 'December' }));
    await assertFails(updateDoc(ref, { isPurchased: true, purchasedBy: 'bob', purchaseMonth: 202612 }));
  });

  test('older apps that send no month can still buy and undo', async () => {
    const list = await listWithItem();
    const ref = doc(raw(BOB), 'shoppingLists', list.id, 'products', 'P1');
    await assertSucceeds(updateDoc(ref, { isPurchased: true, purchasedBy: 'bob', purchasedByName: 'Bob', actualPrice: 100 }));
    await assertSucceeds(updateDoc(ref, { isPurchased: false, purchasedBy: deleteField(), purchasedByName: deleteField(), actualPrice: deleteField() }));
  });

  test('undo reduces the stored month, not the sync month', () => {
    // Bought offline on 30 Nov, synced on 1 Dec.
    const p = { purchaseMonth: '2026-11', purchasedAt: new Date('2026-12-01T00:05:00Z') };
    if (app.purchaseMonthOf(p) !== '2026-11') throw new Error('wrong month');
    // A stale month left by an older app on a later purchase is ignored.
    const stale = { purchaseMonth: '2026-01', purchasedAt: new Date('2026-12-01T10:00:00Z') };
    if (app.purchaseMonthOf(stale) !== '2026-12') throw new Error('stale month used');
  });
});

describe('issue 9 — field types', () => {
  test('list rename must keep a sensible name', async () => {
    const list = await sharedList();
    const ref = doc(raw(BOB), 'shoppingLists', list.id);
    await assertSucceeds(app.renameList(db(BOB), BOB, list, 'নতুন নাম'));
    await assertFails(updateDoc(ref, { name: 42 }));
    await assertFails(updateDoc(ref, { name: '' }));
    await assertFails(updateDoc(ref, { name: 'x'.repeat(81) }));
    await assertFails(updateDoc(ref, { status: 'deleted' }));
    await assertFails(updateDoc(ref, { actualTotal: 'lots' }));
  });

  test('catalog entries must be well-formed', async () => {
    const ref = (u) => doc(raw(u), 'catalog', '8901234567890');
    const good = { name: 'মিনিকেট চাল', categoryId: 'grocery', defaultUnit: 'kg', createdBy: 'bob' };
    await assertFails(setDoc(ref(BOB), { ...good, name: 5 }));
    await assertFails(setDoc(ref(BOB), { ...good, evil: true }));
    await assertFails(setDoc(ref(BOB), { ...good, categoryId: ['x'] }));
    await assertSucceeds(setDoc(ref(BOB), good));
  });

  test('only the first namer corrects the shared entry; others keep a private one', async () => {
    const good = { name: 'ভুল নাম', categoryId: 'grocery', defaultUnit: 'kg', createdBy: 'bob' };
    await assertSucceeds(setDoc(doc(raw(BOB), 'catalog', 'C1234'), good));
    await assertSucceeds(updateDoc(doc(raw(BOB), 'catalog', 'C1234'), { name: 'সঠিক নাম' }));
    await assertFails(updateDoc(doc(raw(BOB), 'catalog', 'C1234'), { createdBy: 'dave' }));
    await assertFails(updateDoc(doc(raw(DAVE), 'catalog', 'C1234'), { name: 'Dave er nam' }));
    await assertSucceeds(setDoc(doc(raw(DAVE), 'users', 'dave', 'catalog', 'C1234'), { name: 'Dave er nam', categoryId: 'grocery', defaultUnit: 'kg' }));
    await assertFails(getDoc(doc(raw(BOB), 'users', 'dave', 'catalog', 'C1234')));
  });
});
