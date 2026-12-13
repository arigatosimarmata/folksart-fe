Future<Map<String, dynamic>> createWebAuthnPasskey({
  required String challenge,
  required String rpId,
  required String rpName,
  required String userId,
  required String userName,
}) => throw UnsupportedError('Passkeys require a WebAuthn-capable browser.');

Future<Map<String, dynamic>> getWebAuthnAssertion({
  required String challenge,
  required String rpId,
  required List<String> allowIds,
}) => throw UnsupportedError('Passkeys require a WebAuthn-capable browser.');
