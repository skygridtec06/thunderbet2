const DEFAULT_DARAJA_SHORT_CODE = '4046271';

function isExpectedDarajaShortCode(value, expected = process.env.DARAJA_TEST_SHORT_CODE || DEFAULT_DARAJA_SHORT_CODE) {
  const normalize = (shortCode) => String(shortCode || '').replace(/\D/g, '');
  const receivedShortCode = normalize(value);
  const expectedShortCode = normalize(expected);
  return receivedShortCode.length > 0 && receivedShortCode === expectedShortCode;
}

module.exports = {
  DEFAULT_DARAJA_SHORT_CODE,
  isExpectedDarajaShortCode,
};
