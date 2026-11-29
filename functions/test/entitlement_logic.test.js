const assert = require('node:assert/strict');
const test = require('node:test');
const {
  entitlementFromSubscription,
  entitlementFromIosJwsPayload,
} = require('../lib/index.js');

const productId = 'outcall_premium_monthly';
const futureExpiry = new Date(Date.now() + 60_000).toISOString();
const pastExpiry = new Date(Date.now() - 60_000).toISOString();

function subscription(subscriptionState, expiryTime = futureExpiry) {
  return {
    subscriptionState,
    lineItems: [{ productId, expiryTime, latestSuccessfulOrderId: 'test-order' }],
  };
}

test('active subscriptions are entitled until expiry', () => {
  const result = entitlementFromSubscription(
    subscription('SUBSCRIPTION_STATE_ACTIVE'),
    productId,
  );
  assert.equal(result.entitled, true);
  assert.equal(result.status, 'active');
});

test('grace-period subscriptions remain entitled', () => {
  const result = entitlementFromSubscription(
    subscription('SUBSCRIPTION_STATE_IN_GRACE_PERIOD'),
    productId,
  );
  assert.equal(result.entitled, true);
  assert.equal(result.status, 'grace');
});

test('canceled subscriptions remain entitled only before expiry', () => {
  const current = entitlementFromSubscription(
    subscription('SUBSCRIPTION_STATE_CANCELED'),
    productId,
  );
  const expired = entitlementFromSubscription(
    subscription('SUBSCRIPTION_STATE_CANCELED', pastExpiry),
    productId,
  );
  assert.equal(current.entitled, true);
  assert.equal(current.status, 'canceled_pending');
  assert.equal(expired.entitled, false);
  assert.equal(expired.status, 'expired');
});

test('on-hold and paused subscriptions are not entitled', () => {
  const onHold = entitlementFromSubscription(
    subscription('SUBSCRIPTION_STATE_ON_HOLD'),
    productId,
  );
  const paused = entitlementFromSubscription(
    subscription('SUBSCRIPTION_STATE_PAUSED'),
    productId,
  );
  assert.equal(onHold.entitled, false);
  assert.equal(paused.entitled, false);
});

test('a mismatched product is rejected', () => {
  assert.throws(
    () => entitlementFromSubscription(subscription('SUBSCRIPTION_STATE_ACTIVE'), 'other_product'),
    /does not match/,
  );
});

test('iOS StoreKit JWS payload grants active entitlement until expiry', () => {
  const result = entitlementFromIosJwsPayload(
    {
      bundleId: 'com.neo3151.huntingcalls',
      productId,
      transactionId: '20000001234',
      originalTransactionId: '20000000001',
      expiresDate: Date.now() + 60_000,
      environment: 'Sandbox',
    },
    productId,
  );
  assert.equal(result.entitled, true);
  assert.equal(result.status, 'active');
  assert.equal(result.originalTransactionId, '20000000001');
});

test('iOS StoreKit JWS payload rejects revoked or mismatched bundle', () => {
  const revoked = entitlementFromIosJwsPayload(
    {
      bundleId: 'com.neo3151.huntingcalls',
      productId,
      transactionId: '20000001234',
      expiresDate: Date.now() + 60_000,
      revocationDate: Date.now() - 1000,
    },
    productId,
  );
  assert.equal(revoked.entitled, false);
  assert.equal(revoked.status, 'revoked');

  assert.throws(
    () =>
      entitlementFromIosJwsPayload(
        {
          bundleId: 'com.other.app',
          productId,
          expiresDate: Date.now() + 60_000,
        },
        productId,
      ),
    /bundleId does not match/,
  );
});
