const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { after, before, beforeEach, test } = require('node:test');

const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const {
  Timestamp,
  deleteDoc,
  doc,
  getDoc,
  runTransaction,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
} = require('firebase/firestore');

const PROJECT_ID = 'demo-parcel-go';
const JOB_ID = 'PGABC2345';
const CUSTOMER_ID = 'customer-1';
const OTHER_CUSTOMER_ID = 'customer-2';
const RIDER_ID = 'rider-1';
const OFFER_ID = `${JOB_ID}_${RIDER_ID}`;
const FARES_COLLECTION = 'fareOffers';

let testEnv;

before(async () => {
  const emulator = (process.env.FIRESTORE_EMULATOR_HOST ||
    '127.0.0.1:8080').split(':');
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      host: emulator[0],
      port: Number(emulator[1]),
      rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
    },
  });
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

after(async () => {
  await testEnv.cleanup();
});

function timestampAfter(minutes) {
  return Timestamp.fromDate(new Date(Date.now() + minutes * 60 * 1000));
}

function profile(uid, name, role, isOnline, extra = {}) {
  return {
    uid,
    name,
    email: `${uid}@example.com`,
    phone: '+923001234567',
    role,
    isOnline,
    rating: 0,
    createdAt: Timestamp.now(),
    dob: Timestamp.fromDate(new Date('1995-01-01T00:00:00Z')),
    cnic: role === 'customer' ? '3520212345671' : '3520212345672',
    city: 'Lahore',
    deleting: false,
    ...extra,
  };
}

function place(address) {
  return { address, lat: 31.5204, lng: 74.3587 };
}

function jobData({
  status = 'open',
  riderId = null,
  riderEarning = 120,
  agreedFare,
  expiresAt = timestampAfter(30),
  fareOffersEnabled = true,
  takenAt,
  cancelReason,
  cancelledAt,
} = {}) {
  return {
    trackingId: JOB_ID,
    customerId: CUSTOMER_ID,
    status,
    riderId,
    pickup: place('Pickup address'),
    drop: place('Drop address'),
    category: 'other',
    size: 'small',
    weightKg: 1,
    fragile: false,
    speed: 'standard',
    price: 150,
    riderEarning,
    roadKm: 1.2,
    createdAt: Timestamp.now(),
    fareOffersEnabled,
    expiresAt,
    extensions: 0,
    ...(agreedFare === undefined ? {} : { agreedFare }),
    ...(takenAt === undefined ? {} : { takenAt }),
    ...(cancelReason === undefined ? {} : { cancelReason }),
    ...(cancelledAt === undefined ? {} : { cancelledAt }),
  };
}

function shipmentData({
  status = 'created',
  riderId = null,
  price = 150,
  expiresAt = timestampAfter(30),
  fareOffersEnabled = true,
  assignedAt,
  cancelReason,
  cancelledAt,
} = {}) {
  return {
    trackingId: JOB_ID,
    customerId: CUSTOMER_ID,
    riderId,
    status,
    pickup: place('Pickup address'),
    drop: place('Drop address'),
    category: 'other',
    size: 'small',
    weightKg: 1,
    fragile: false,
    speed: 'standard',
    receiverName: 'Receiver One',
    receiverPhone: '+923001234567',
    notes: '',
    hasPhoto: false,
    price,
    etaMinutes: 20,
    roadKm: 1.2,
    priceLines: [],
    paymentMethod: 'cash',
    payer: 'sender',
    createdAt: Timestamp.now(),
    fareOffersEnabled,
    expiresAt,
    extensions: 0,
    ...(assignedAt === undefined ? {} : { assignedAt }),
    ...(cancelReason === undefined ? {} : { cancelReason }),
    ...(cancelledAt === undefined ? {} : { cancelledAt }),
  };
}

function offerData(fare) {
  return {
    shipmentId: JOB_ID,
    customerId: CUSTOMER_ID,
    riderId: RIDER_ID,
    amount: fare,
    fare,
    pickupDistanceKm: 2.1,
    status: 'pending',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

async function seed({
  applicationStatus = 'approved',
  riderActiveJobId = null,
  job = jobData(),
  shipment = shipmentData(),
  seedOffer = true,
  riderDeleting = false,
  customerDeleting = false,
} = {}) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(
      doc(db, 'users', CUSTOMER_ID),
      profile(CUSTOMER_ID, 'Customer One', 'customer', false, {
        deleting: customerDeleting,
      }),
    );
    await setDoc(
      doc(db, 'users', OTHER_CUSTOMER_ID),
      profile(OTHER_CUSTOMER_ID, 'Customer Two', 'customer', false, {
        cnic: '3520212345673',
      }),
    );
    await setDoc(
      doc(db, 'users', RIDER_ID),
      profile(RIDER_ID, 'Rider One', 'rider', true, {
        activeJobId: riderActiveJobId,
        deleting: riderDeleting,
      }),
    );
    await setDoc(doc(db, 'riderApplications', RIDER_ID), {
      status: applicationStatus,
    });
    await setDoc(doc(db, 'jobs', JOB_ID), job);
    await setDoc(doc(db, 'shipments', JOB_ID), shipment);
    if (seedOffer) {
      await setDoc(
        doc(db, FARES_COLLECTION, OFFER_ID),
        offerData(300),
      );
    }
  });
}

function dbFor(uid) {
  return testEnv
    .authenticatedContext(uid, { email_verified: true })
    .firestore();
}

function chooseBatch(
  db,
  {
    riderEarning = 240,
    notificationTitle = 'Offer accepted',
    notificationBody = 'Your offer was accepted',
  } = {},
) {
  const batch = writeBatch(db);
  batch.update(doc(db, 'jobs', JOB_ID), {
    status: 'taken',
    riderId: RIDER_ID,
    agreedFare: 300,
    riderEarning,
    takenAt: serverTimestamp(),
  });
  batch.update(doc(db, 'shipments', JOB_ID), {
    status: 'assigned',
    riderId: RIDER_ID,
    price: 300,
    assignedAt: serverTimestamp(),
  });
  batch.set(doc(db, 'shipments', JOB_ID, 'events', 'assigned'), {
    status: 'assigned',
    at: serverTimestamp(),
    by: CUSTOMER_ID,
  });
  batch.update(doc(db, 'users', RIDER_ID), { activeJobId: JOB_ID });
  batch.update(doc(db, FARES_COLLECTION, OFFER_ID), {
    status: 'accepted',
    acceptedAt: serverTimestamp(),
  });
  batch.set(doc(db, 'notifications', `${JOB_ID}_offer_accepted`), {
    userId: RIDER_ID,
    kind: 'offer_accepted',
    title: notificationTitle,
    body: notificationBody,
    shipmentId: JOB_ID,
    read: false,
    createdAt: serverTimestamp(),
  });
  return batch;
}

test('valid customer choose commits the assignment batch', async () => {
  await seed();
  const db = dbFor(CUSTOMER_ID);
  await assertSucceeds(chooseBatch(db).commit());

  const job = await getDoc(doc(db, 'jobs', JOB_ID));
  const offer = await getDoc(doc(db, FARES_COLLECTION, OFFER_ID));
  const notification = await getDoc(
    doc(dbFor(RIDER_ID), 'notifications', `${JOB_ID}_offer_accepted`),
  );
  assert.equal(job.data().status, 'taken');
  assert.equal(job.data().agreedFare, 300);
  assert.equal(job.data().riderEarning, 240);
  assert.equal(offer.data().status, 'accepted');
  assert.equal(notification.data().title, 'Offer accepted');
});

test('a rider can send a first offer and its fixed notification', async () => {
  await seed({ seedOffer: false });
  const db = dbFor(RIDER_ID);
  const offerRef = doc(db, FARES_COLLECTION, OFFER_ID);
  const notificationRef = doc(db, 'notifications', `${JOB_ID}_offer_${RIDER_ID}`);

  await assertSucceeds(
    runTransaction(db, async (transaction) => {
      await transaction.get(doc(db, 'jobs', JOB_ID));
      await transaction.get(doc(db, 'users', RIDER_ID));
      const existing = await transaction.get(offerRef);
      transaction.set(offerRef, offerData(300));
      if (!existing.exists()) {
        transaction.set(notificationRef, {
          userId: CUSTOMER_ID,
          kind: 'new_offer',
          title: 'New offer',
          body: 'New offer received',
          shipmentId: JOB_ID,
          read: false,
          createdAt: serverTimestamp(),
        });
      }
    }),
  );
});

test('offer fare below the lower bound is denied', async () => {
  await seed({ seedOffer: false });
  const db = dbFor(RIDER_ID);
  await assertFails(
    setDoc(doc(db, FARES_COLLECTION, OFFER_ID), offerData(0)),
  );
});

test('offer fare above the upper bound is denied', async () => {
  await seed({ seedOffer: false });
  const db = dbFor(RIDER_ID);
  await assertFails(
    setDoc(doc(db, FARES_COLLECTION, OFFER_ID), offerData(50001)),
  );
});

test('a different customer cannot choose the offer', async () => {
  await seed();
  await assertFails(chooseBatch(dbFor(OTHER_CUSTOMER_ID)).commit());
});

test('an expired job cannot be assigned', async () => {
  await seed({
    job: jobData({ expiresAt: timestampAfter(-1) }),
    shipment: shipmentData({ expiresAt: timestampAfter(-1) }),
  });
  await assertFails(chooseBatch(dbFor(CUSTOMER_ID)).commit());
});

test('a rider with activeJobId cannot send an offer', async () => {
  await seed({
    seedOffer: false,
    riderActiveJobId: 'PGXYZ2345',
  });
  await assertFails(
    setDoc(doc(dbFor(RIDER_ID), FARES_COLLECTION, OFFER_ID), offerData(300)),
  );
});

test('an unapproved rider cannot send an offer', async () => {
  await seed({
    seedOffer: false,
    applicationStatus: 'pending',
  });
  await assertFails(
    setDoc(doc(dbFor(RIDER_ID), FARES_COLLECTION, OFFER_ID), offerData(300)),
  );
});

test('a tampered riderEarning is denied', async () => {
  await seed();
  await assertFails(
    chooseBatch(dbFor(CUSTOMER_ID), { riderEarning: 239 }).commit(),
  );
});

test('a customer cannot choose a rider who already has an active job', async () => {
  await seed({ riderActiveJobId: 'PGXYZ2345' });
  await assertFails(chooseBatch(dbFor(CUSTOMER_ID)).commit());
});

test('a customer cannot choose an unapproved rider', async () => {
  await seed({ applicationStatus: 'pending' });
  await assertFails(chooseBatch(dbFor(CUSTOMER_ID)).commit());
});

test('cancelling after pickup or in transit is denied', async () => {
  for (const status of ['picked_up', 'in_transit']) {
    await testEnv.clearFirestore();
    await seed({
      job: jobData({
        status: 'taken',
        riderId: RIDER_ID,
        agreedFare: 300,
        riderEarning: 240,
        takenAt: Timestamp.now(),
      }),
      shipment: shipmentData({
        status,
        riderId: RIDER_ID,
        price: 300,
        assignedAt: Timestamp.now(),
      }),
      riderActiveJobId: JOB_ID,
    });

    const db = dbFor(CUSTOMER_ID);
    const batch = writeBatch(db);
    batch.update(doc(db, 'shipments', JOB_ID), {
      status: 'cancelled',
      cancelReason: 'customer',
      cancelledAt: serverTimestamp(),
    });
    batch.update(doc(db, 'jobs', JOB_ID), {
      status: 'cancelled',
      cancelReason: 'customer',
      cancelledAt: serverTimestamp(),
    });
    batch.set(doc(db, 'shipments', JOB_ID, 'events', 'cancelled'), {
      status: 'cancelled',
      at: serverTimestamp(),
      by: CUSTOMER_ID,
    });
    batch.update(doc(db, 'users', RIDER_ID), { activeJobId: null });
    batch.set(doc(db, 'notifications', `${JOB_ID}_cancelled`), {
      userId: RIDER_ID,
      kind: 'booking_cancelled',
      title: 'Booking cancelled',
      body: `Tracking ID ${JOB_ID}`,
      shipmentId: JOB_ID,
      read: false,
      createdAt: serverTimestamp(),
    });

    await assertFails(batch.commit());
  }
});

test('a forged offer accepted notification is denied', async () => {
  await seed();
  await assertFails(
    chooseBatch(dbFor(CUSTOMER_ID), {
      notificationTitle: 'Offer accepted - pay outside the app',
    }).commit(),
  );
});

test('fare offers require the deleting flag before removal', async () => {
  await seed();
  const riderDb = dbFor(RIDER_ID);
  await assertFails(deleteDoc(doc(riderDb, FARES_COLLECTION, OFFER_ID)));

  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'users', RIDER_ID), {
      deleting: true,
    });
  });

  await assertSucceeds(deleteDoc(doc(riderDb, FARES_COLLECTION, OFFER_ID)));
});

test('customer deletion removes offers for the customer\'s jobs', async () => {
  await seed({ customerDeleting: true });
  const customerDb = dbFor(CUSTOMER_ID);
  await assertSucceeds(
    deleteDoc(doc(customerDb, FARES_COLLECTION, OFFER_ID)),
  );
});

test('account deletion is denied while the rider has activeJobId', async () => {
  await seed({ riderActiveJobId: 'PGXYZ2345', riderDeleting: true });
  await assertFails(deleteDoc(doc(dbFor(RIDER_ID), 'users', RIDER_ID)));
});

test('customer account deletion cannot remove a moving booking', async () => {
  for (const status of ['assigned', 'picked_up', 'in_transit']) {
    await testEnv.clearFirestore();
    await seed({
      customerDeleting: true,
      seedOffer: false,
      job: jobData({
        status: 'taken',
        riderId: RIDER_ID,
        agreedFare: 300,
        riderEarning: 240,
        takenAt: Timestamp.now(),
      }),
      shipment: shipmentData({
        status,
        riderId: RIDER_ID,
        price: 300,
        assignedAt: Timestamp.now(),
      }),
    });

    const db = dbFor(CUSTOMER_ID);
    const batch = writeBatch(db);
    batch.delete(doc(db, 'shipments', JOB_ID));
    batch.delete(doc(db, 'jobs', JOB_ID));
    await assertFails(batch.commit());
  }
});
