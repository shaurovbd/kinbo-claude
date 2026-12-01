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

export const monthKey = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;

const listRef = (db, id) => doc(db, 'shoppingLists', id);
const productRef = (db, listId, id) => doc(db, 'shoppingLists', listId, 'products', id);
const expenseRef = (db, listId, productId) => doc(db, 'expenses', `${listId}_${productId}`);
const statsRef = (db, uid, date) => doc(db, 'users', uid, 'monthlyStats', monthKey(date));

const touch = (user) => ({ updatedAt: serverTimestamp(), updatedBy: user.uid });

/** `list` is what the client knows: { id, name, memberIds }. */
function logActivity(db, batch, list, user, type, productName = '') {
  batch.set(doc(collection(db, 'shoppingLists', list.id, 'activities')), {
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
  logActivity(db, batch, { id, name, memberIds: [user.uid] }, user, 'created_list');
  return batch.commit();
}

export const renameList = (db, user, list, name) => updateDoc(listRef(db, list.id), { name, ...touch(user) });

export const setArchived = (db, user, list, archived) =>
  updateDoc(listRef(db, list.id), { status: archived ? 'archived' : 'active', ...touch(user) });

export async function deleteList(db, list) {
  const queries = [
    collection(db, 'shoppingLists', list.id, 'products'),
    query(collection(db, 'shoppingLists', list.id, 'activities'), where('memberIds', 'array-contains', list.ownerId)),
  ];
  for (const q of queries) {
    const snap = await getDocs(query(q, limit(200)));
    if (snap.empty) continue;
    const batch = writeBatch(db);
    snap.docs.forEach((d) => batch.delete(d.ref));
    await batch.commit();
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
  for (const d of products.docs) {
    const p = d.data();
    batch.set(doc(collection(db, 'shoppingLists', newId, 'products')), {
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
    });
  }
  return batch.commit();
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
  logActivity(db, batch, list, user, 'added', draft.name);
  return batch.commit();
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
      batch.set(statsRef(db, user.uid, product.purchasedAt ?? new Date()), { totalSpent: increment(newPrice - oldPrice), byCategory }, { merge: true });
    }
  }
  batch.update(listRef(db, list.id), listChanges);
  return batch.commit();
}

export function buy(db, user, list, product) {
  const price = product.actualPrice ?? product.estimatedPrice ?? 0;
  const now = new Date();
  const batch = writeBatch(db);
  batch.update(productRef(db, list.id, product.id), {
    isPurchased: true,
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
    month: monthKey(now),
    purchasedAt: serverTimestamp(),
  });
  batch.set(
    statsRef(db, user.uid, now),
    { totalSpent: increment(price), byCategory: { [product.categoryId]: increment(price) }, purchaseCount: increment(1) },
    { merge: true },
  );
  logActivity(db, batch, list, user, 'bought', product.name);
  return batch.commit();
}

export function undoBuy(db, user, list, product) {
  const price = product.actualPrice ?? product.estimatedPrice ?? 0;
  const batch = writeBatch(db);
  batch.update(productRef(db, list.id, product.id), {
    isPurchased: false,
    purchasedBy: deleteField(),
    purchasedByName: deleteField(),
    purchasedAt: deleteField(),
    actualPrice: deleteField(),
    updatedAt: serverTimestamp(),
  });
  batch.update(listRef(db, list.id), { purchasedCount: increment(-1), actualTotal: increment(-price), ...touch(user) });
  batch.delete(expenseRef(db, list.id, product.id));
  batch.set(
    statsRef(db, user.uid, product.purchasedAt ?? new Date()),
    { totalSpent: increment(-price), byCategory: { [product.categoryId]: increment(-price) }, purchaseCount: increment(-1) },
    { merge: true },
  );
  logActivity(db, batch, list, user, 'unbought', product.name);
  return batch.commit();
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
        statsRef(db, user.uid, product.purchasedAt ?? new Date()),
        { totalSpent: increment(-price), byCategory: { [product.categoryId]: increment(-price) }, purchaseCount: increment(-1) },
        { merge: true },
      );
    }
  }
  batch.update(listRef(db, list.id), changes);
  logActivity(db, batch, list, user, 'removed', product.name);
  return batch.commit();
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
    inviteEpoch: increment(1),
  });

export const revokeInvites = (db, list) => updateDoc(listRef(db, list.id), { inviteEpoch: increment(1) });

export const removeLegacyJoinCode = (db, list) => updateDoc(listRef(db, list.id), { joinCode: deleteField() });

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
