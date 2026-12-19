const test = require('node:test');
const assert = require('node:assert/strict');
const { isExpectedDarajaShortCode } = require('./darajaShortCode');

test('accepts the configured Paybill and rejects the previous Paybill', () => {
  assert.equal(isExpectedDarajaShortCode('4046271', '4046271'), true);
  assert.equal(isExpectedDarajaShortCode('4320291', '4046271'), false);
});

test('normalizes formatting but rejects a missing business shortcode', () => {
  assert.equal(isExpectedDarajaShortCode('404 6271', '4046271'), true);
  assert.equal(isExpectedDarajaShortCode(undefined, '4046271'), false);
});
