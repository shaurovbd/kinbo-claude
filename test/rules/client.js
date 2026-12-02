// The app's writes, copied shape for shape from the Dart repositories, so the
// rules are tested against what real phones send:
//   lib/features/shopping_lists/data/firestore_list_repository.dart
//   lib/features/collaboration/data/firestore_collaboration_repository.dart
//   lib/features/authentication/data/firebase_auth_repository.dart
// If a repository changes its writes, change this file too.
import {
  arrayRemove,
  arrayUnion,
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  increment,
  limit,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

// users/{uid}/itemMemory/{key}: what the app remembers about an item. The app's
// key is SuggestionEngine.normalize; a simpler one is enough for the rules.
const memoryRef = (db, uid, name) =>
  doc(db, 'users', uid, 'itemMemory', encodeURIComponent(name.trim().toLowerCase().replace(/\s+/g, ' ')));

export const monthKey = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;

const listRef = (db, id) => doc(db, 'shoppingLists', id);
const productRef = (db, listId, id) => doc(db, 'shoppingLists', listId, 'products', id);
const expenseRef = (db, listId, productId) => doc(db, 'expenses', `${listId}_${productId}`);
const statsRef = (db, uid, month) => doc(db, 'users', uid, 'monthlyStats', month);
/** Same rule as purchaseMonthFor() in models.dart. */
export function purchaseMonthOf(product, now = new Date()) {
  const ok = typeof product.purchaseMonth === 'string' && /^\d{4}-(0[1-9]|1[0-2])$/.test(product.purchaseMonth);
  if (!product.purchasedAt) return ok ? product.purchaseMonth : monthKey(now);
  const fromTime = monthKey(product.purchasedAt);
  if (!ok) return fromTime;
  const idx = (k) => Number(k.slice(0, 4)) * 12 + Number(k.slice(5, 7));
  return Math.abs(idx(product.purchaseMonth) - idx(fromTime)) <= 1 ? product.purchaseMonth : fromTime;
}

const touch = (user) => ({ updatedAt: serverTimestamp(), updatedBy: user.uid });

/**
 * `list` is what the client knows: { id, name, memberIds }. Written on its
 * own after the real change (issue 5), so its failure cannot undo it.
 * Returns the activity write so tests can check it.
 */
export function logActivity(db, list, user, type, productName = '') {
  return setDoc(doc(collection(db, 'shoppingLists', list.id, 'activities')), {
    type,
    actorId: user.uid,
    actorName: user.name,
    productName,
    listId: list.id,
    listName: list.name,
    memberIds: list.memberIds,
    createdAt: serverTimestamp(),
    expireAt: Timestamp.fromDate(new Date(Date.now() + 90 * 864e5)),
  });
}

/** The change's batch, then the activity on its own (like the app). */
async function commitThenLog(batch, log) {
  await batch.commit();
  await log().catch(() => {});
}

// ------------------------------------------------------------------ lists

export function createList(db, user, id, name) {
  const batch = writeBatch(db);
  batch.set(listRef(db, id), {
    name,
    ownerId: user.uid,
    memberIds: [user.uid],
    roles: { [user.uid]: 'owner' },
    memberNames: { [user.uid]: user.name },
    status: 'active',
    estimatedTotal: 0,
    actualTotal: 0,
    itemCount: 0,
    purchasedCount: 0,
    createdAt: serverTimestamp(),
    ...touch(user),
  });
  return commitThenLog(batch, () => logActivity(db, { id, name, memberIds: [user.uid] }, user, 'created_list'));
}

export async function createListWithItems(db, user, id, name, items) {
  const batch = writeBatch(db);
  batch.set(listRef(db, id), {
    name,
    ownerId: user.uid,
    memberIds: [user.uid],
    roles: { [user.uid]: 'owner' },
    memberNames: { [user.uid]: user.name },
    status: 'active',
    estimatedTotal: 0,
    actualTotal: 0,
    itemCount: items.length,
    purchasedCount: 0,
    createdAt: serverTimestamp(),
    ...touch(user),
  });
  const first = Date.now();
  const docs = items.map((d, i) => ({
      name: d.name,
      nameLower: d.name.toLowerCase(),
      quantity: d.quantity,
      unit: d.unit,
      categoryId: d.categoryId,
      estimatedPrice: null,
      note: null,
      isPurchased: false,
      addedBy: user.uid,
      addedByName: user.name,
      addedAt: serverTimestamp(),
      sortOrder: first + i,
      updatedAt: serverTimestamp(),
  }));
  await commitItemBatches(db, batch, id, docs);
  await logActivity(db, { id, name, memberIds: [user.uid] }, user, 'created_list').catch(() => {});
}

export const renameList = (db, user, list, name) => updateDoc(listRef(db, list.id), { name, ...touch(user) });

export const setArchived = (db, user, list, archived) =>
  updateDoc(listRef(db, list.id), { status: archived ? 'archived' : 'active', ...touch(user) });

// Same batch sizes as the app (FirestoreListRepository): rules may read at
// most 20 documents per batch.
export const ITEMS_PER_BATCH = 8;
export const DELETES_PER_BATCH = 15;

/** first, then the items, at most ITEMS_PER_BATCH per batch, committed in order. */
async function commitItemBatches(db, first, listId, items) {
  const batches = [first];
  let inBatch = 0;
  for (const item of items) {
    if (inBatch === ITEMS_PER_BATCH) {
      batches.push(writeBatch(db));
      inBatch = 0;
    }
    batches[batches.length - 1].set(doc(collection(db, 'shoppingLists', listId, 'products')), item);
    inBatch++;
  }
  await Promise.all(batches.map((b) => b.commit()));
}

export async function deleteList(db, list) {
  const queries = [
    collection(db, 'shoppingLists', list.id, 'products'),
    query(collection(db, 'shoppingLists', list.id, 'activities'), where('memberIds', 'array-contains', list.ownerId)),
  ];
  for (const q of queries) {
    for (;;) {
      const snap = await getDocs(query(q, limit(DELETES_PER_BATCH)));
      if (snap.empty) break;
      const batch = writeBatch(db);
      snap.docs.forEach((d) => batch.delete(d.ref));
      await batch.commit();
      if (snap.size < DELETES_PER_BATCH) break;
    }
  }
  await deleteDoc(listRef(db, list.id));
}

export async function duplicateList(db, user, list, newId, newName) {
  const products = await getDocs(collection(db, 'shoppingLists', list.id, 'products'));
  const batch = writeBatch(db);
  const estimated = products.docs.reduce((sum, d) => sum + (d.data().estimatedPrice ?? 0), 0);
  batch.set(listRef(db, newId), {
    name: newName,
    ownerId: user.uid,
    memberIds: [user.uid],
    roles: { [user.uid]: 'owner' },
    memberNames: { [user.uid]: user.name },
    status: 'active',
    estimatedTotal: estimated,
    actualTotal: 0,
    itemCount: products.size,
    purchasedCount: 0,
    createdAt: serverTimestamp(),
    ...touch(user),
  });
  const items = products.docs.map((d) => {
    const p = d.data();
    return {
      name: p.name,
      nameLower: p.name.toLowerCase(),
      quantity: p.quantity,
      unit: p.unit,
      categoryId: p.categoryId,
      estimatedPrice: p.estimatedPrice ?? null,
      note: p.note ?? null,
      isPurchased: false,
      addedBy: user.uid,
      addedByName: user.name,
      addedAt: serverTimestamp(),
      sortOrder: p.sortOrder,
      updatedAt: serverTimestamp(),
    };
  });
  return commitItemBatches(db, batch, newId, items);
}

// ------------------------------------------------------------------ products

export function addProduct(db, user, list, productId, draft) {
  const batch = writeBatch(db);
  batch.set(productRef(db, list.id, productId), {
    name: draft.name,
    nameLower: draft.name.toLowerCase(),
    quantity: draft.quantity ?? 1,
    unit: draft.unit ?? 'pcs',
    categoryId: draft.categoryId ?? 'other',
    estimatedPrice: draft.estimatedPrice ?? null,
    note: draft.note ?? null,
    isPurchased: false,
    addedBy: user.uid,
    addedByName: user.name,
    addedAt: serverTimestamp(),
    sortOrder: Date.now(),
    updatedAt: serverTimestamp(),
  });
  batch.update(listRef(db, list.id), {
    itemCount: increment(1),
    estimatedTotal: increment(draft.estimatedPrice ?? 0),
    ...touch(user),
  });
  batch.set(
    memoryRef(db, user.uid, draft.name),
    {
      name: draft.name,
      quantity: draft.quantity ?? 1,
      unit: draft.unit ?? 'pcs',
      categoryId: draft.categoryId ?? 'other',
      uses: increment(1),
      updatedAt: serverTimestamp(),
    },
    { merge: true },
  );
  return commitThenLog(batch, () => logActivity(db, list, user, 'added', draft.name));
}

/** `product` is what the client knows about the item before the edit. */
export function updateProduct(db, user, list, product, draft, actualPrice) {
  const isBuyer = product.purchasedBy === user.uid;
  if (product.isPurchased && !isBuyer) {
    actualPrice = product.actualPrice;
    draft = { ...draft, categoryId: product.categoryId, estimatedPrice: product.estimatedPrice ?? null };
  }
  const batch = writeBatch(db);
  const fields = {
    name: draft.name,
    nameLower: draft.name.toLowerCase(),
    quantity: draft.quantity ?? 1,
    unit: draft.unit ?? 'pcs',
    categoryId: draft.categoryId ?? 'other',
    estimatedPrice: draft.estimatedPrice ?? null,
    note: draft.note ?? null,
    updatedAt: serverTimestamp(),
  };
  if (product.isPurchased) fields.actualPrice = actualPrice ?? null;
  batch.update(productRef(db, list.id, product.id), fields);
  const listChanges = {
    estimatedTotal: increment((draft.estimatedPrice ?? 0) - (product.estimatedPrice ?? 0)),
    updatedAt: serverTimestamp(),
  };
  if (product.isPurchased && isBuyer) {
    const oldPrice = product.actualPrice ?? product.estimatedPrice ?? 0;
    const newPrice = actualPrice ?? draft.estimatedPrice ?? 0;
    const changedCategory = draft.categoryId !== product.categoryId;
    if (newPrice !== oldPrice || changedCategory) {
      listChanges.actualTotal = increment(newPrice - oldPrice);
      batch.update(expenseRef(db, list.id, product.id), { amount: newPrice, categoryId: draft.categoryId, productName: draft.name });
      const byCategory = changedCategory
        ? { [product.categoryId]: increment(-oldPrice), [draft.categoryId]: increment(newPrice) }
        : { [draft.categoryId]: increment(newPrice - oldPrice) };
      batch.set(statsRef(db, user.uid, purchaseMonthOf(product)), { totalSpent: increment(newPrice - oldPrice), byCategory }, { merge: true });
    }
  }
  batch.update(listRef(db, list.id), listChanges);
  return batch.commit();
}

export function buy(db, user, list, product) {
  const price = product.actualPrice ?? product.estimatedPrice ?? 0;
  const now = new Date();
  const month = monthKey(now);
  const batch = writeBatch(db);
  batch.update(productRef(db, list.id, product.id), {
    isPurchased: true,
    purchaseMonth: month,
    purchasedBy: user.uid,
    purchasedByName: user.name,
    purchasedAt: serverTimestamp(),
    actualPrice: price,
    updatedAt: serverTimestamp(),
  });
  batch.update(listRef(db, list.id), { purchasedCount: increment(1), actualTotal: increment(price), ...touch(user) });
  batch.set(expenseRef(db, list.id, product.id), {
    listId: list.id,
    productId: product.id,
    productName: product.name,
    listName: list.name,
    payerId: user.uid,
    amount: price,
    categoryId: product.categoryId,
    month,
    purchasedAt: serverTimestamp(),
  });
  batch.set(
    statsRef(db, user.uid, month),
    { totalSpent: increment(price), byCategory: { [product.categoryId]: increment(price) }, purchaseCount: increment(1) },
    { merge: true },
  );
  if (price > 0) {
    batch.set(
      memoryRef(db, user.uid, product.name),
      { name: product.name, lastPrice: price, priceQuantity: product.quantity ?? 1, priceUnit: product.unit ?? 'pcs', updatedAt: serverTimestamp() },
      { merge: true },
    );
  }
  return commitThenLog(batch, () => logActivity(db, list, user, 'bought', product.name));
}

export function undoBuy(db, user, list, product) {
  const price = product.actualPrice ?? product.estimatedPrice ?? 0;
  const batch = writeBatch(db);
  batch.update(productRef(db, list.id, product.id), {
    isPurchased: false,
    purchaseMonth: deleteField(),
    purchasedBy: deleteField(),
    purchasedByName: deleteField(),
    purchasedAt: deleteField(),
    actualPrice: deleteField(),
    updatedAt: serverTimestamp(),
  });
  batch.update(listRef(db, list.id), { purchasedCount: increment(-1), actualTotal: increment(-price), ...touch(user) });
  batch.delete(expenseRef(db, list.id, product.id));
  batch.set(
    statsRef(db, user.uid, purchaseMonthOf(product)),
    { totalSpent: increment(-price), byCategory: { [product.categoryId]: increment(-price) }, purchaseCount: increment(-1) },
    { merge: true },
  );
  return commitThenLog(batch, () => logActivity(db, list, user, 'unbought', product.name));
}

export function removeProduct(db, user, list, product) {
  const batch = writeBatch(db);
  batch.delete(productRef(db, list.id, product.id));
  const changes = { itemCount: increment(-1), estimatedTotal: increment(-(product.estimatedPrice ?? 0)), ...touch(user) };
  if (product.isPurchased) {
    const price = product.actualPrice ?? product.estimatedPrice ?? 0;
    changes.purchasedCount = increment(-1);
    changes.actualTotal = increment(-price);
    if (product.purchasedBy === user.uid) {
      batch.delete(expenseRef(db, list.id, product.id));
      batch.set(
        statsRef(db, user.uid, purchaseMonthOf(product)),
        { totalSpent: increment(-price), byCategory: { [product.categoryId]: increment(-price) }, purchaseCount: increment(-1) },
        { merge: true },
      );
    }
  }
  batch.update(listRef(db, list.id), changes);
  return commitThenLog(batch, () => logActivity(db, list, user, 'removed', product.name));
}

// ------------------------------------------------------------------ collaboration

export const createInvite = (db, user, list, code, role, expiresAt = new Date(Date.now() + 7 * 864e5), epoch = list.inviteEpoch ?? 0) =>
  setDoc(doc(db, 'invites', code), {
    listId: list.id,
    listName: list.name,
    role,
    epoch,
    createdBy: user.uid,
    createdAt: serverTimestamp(),
    expiresAt: Timestamp.fromDate(expiresAt),
  });

export async function join(db, user, code) {
  const invite = await getDoc(doc(db, 'invites', code));
  const { listId, role } = invite.data();
  const batch = writeBatch(db);
  batch.set(doc(db, 'shoppingLists', listId, 'joins', user.uid), { code, joinedAt: serverTimestamp() });
  batch.update(listRef(db, listId), {
    memberIds: arrayUnion(user.uid),
    [`roles.${user.uid}`]: role,
    [`memberNames.${user.uid}`]: user.name,
  });
  await batch.commit();
  return listId;
}

export const setRole = (db, list, memberId, role) => updateDoc(listRef(db, list.id), { [`roles.${memberId}`]: role });

export const removeMember = (db, list, memberId) =>
  updateDoc(listRef(db, list.id), {
    memberIds: arrayRemove(memberId),
    [`roles.${memberId}`]: deleteField(),
    [`memberNames.${memberId}`]: deleteField(),
    [`memberPhotos.${memberId}`]: deleteField(),
    inviteEpoch: increment(1),
  });

export const revokeInvites = (db, list) => updateDoc(listRef(db, list.id), { inviteEpoch: increment(1) });

export const removeLegacyJoinCode = (db, list) => updateDoc(listRef(db, list.id), { joinCode: deleteField() });

/** The app keeps each member's own profile photo on the list (null removes it). */
export const setMyPhoto = (db, user, list, url) =>
  updateDoc(listRef(db, list.id), { [`memberPhotos.${user.uid}`]: url ?? deleteField() });

export const leave = (db, user, list) =>
  updateDoc(listRef(db, list.id), {
    memberIds: arrayRemove(user.uid),
    [`roles.${user.uid}`]: deleteField(),
    [`memberNames.${user.uid}`]: deleteField(),
  });

/** deleteAccount(): the owner of a shared list hands it to another member. */
export const handOver = (db, user, list, heir) =>
  updateDoc(listRef(db, list.id), {
    ownerId: heir,
    memberIds: arrayRemove(user.uid),
    [`roles.${heir}`]: 'owner',
    [`roles.${user.uid}`]: deleteField(),
    [`memberNames.${user.uid}`]: deleteField(),
  });
