import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

String _b64Url(Uint8List bytes) => base64Url.encode(bytes).replaceAll('=', '');

Uint8List _fromB64Url(String input) {
  final pad = (4 - input.length % 4) % 4;
  return base64Url.decode(input + ('=' * pad));
}

Future<Map<String, dynamic>> createWebAuthnPasskey({
  required String challenge,
  required String rpId,
  required String rpName,
  required String userId,
  required String userName,
}) async {
  final credentials = web.window.navigator.credentials;
  final publicKey =
      {
            'challenge': _fromB64Url(challenge).toJS,
            'rp': {'id': rpId, 'name': rpName},
            'user': {
              'id': _fromB64Url(userId).toJS,
              'name': userName,
              'displayName': userName,
            },
            'pubKeyCredParams': [
              {'type': 'public-key', 'alg': -7},
              {'type': 'public-key', 'alg': -8},
            ],
            'timeout': 60000,
            'attestation': 'none',
          }.jsify()!
          as web.PublicKeyCredentialCreationOptions;

  final cred = await credentials
      .create(web.CredentialCreationOptions(publicKey: publicKey))
      .toDart;
  if (cred == null) {
    throw StateError('Passkey creation was cancelled.');
  }
  final pkCred = cred as web.PublicKeyCredential;
  final response = pkCred.response as web.AuthenticatorAttestationResponse;
  final clientData = Uint8List.view(response.clientDataJSON.toDart);
  final spkiObj = response.callMethod<JSArrayBuffer?>('getPublicKey'.toJS);
  if (spkiObj == null) {
    throw StateError('Browser did not return a WebAuthn SPKI public key.');
  }
  final spkiBytes = Uint8List.view(spkiObj.toDart);
  return {
    'credentialId': pkCred.id,
    'clientDataJson': _b64Url(clientData),
    'publicKeySpki': _b64Url(spkiBytes),
  };
}

Future<Map<String, dynamic>> getWebAuthnAssertion({
  required String challenge,
  required String rpId,
  required List<String> allowIds,
}) async {
  final credentials = web.window.navigator.credentials;
  final publicKey =
      {
            'challenge': _fromB64Url(challenge).toJS,
            'rpId': rpId,
            'allowCredentials': [
              for (final id in allowIds)
                {'type': 'public-key', 'id': _fromB64Url(id).toJS},
            ],
            'timeout': 60000,
            'userVerification': 'required',
          }.jsify()!
          as web.PublicKeyCredentialRequestOptions;

  final cred = await credentials
      .get(web.CredentialRequestOptions(publicKey: publicKey))
      .toDart;
  if (cred == null) {
    throw StateError('Passkey sign-in was cancelled.');
  }
  final pkCred = cred as web.PublicKeyCredential;
  final response = pkCred.response as web.AuthenticatorAssertionResponse;
  final clientData = Uint8List.view(response.clientDataJSON.toDart);
  final authData = Uint8List.view(response.authenticatorData.toDart);
  final sig = Uint8List.view(response.signature.toDart);
  return {
    'credentialId': pkCred.id,
    'clientDataJson': _b64Url(clientData),
    'authenticatorData': _b64Url(authData),
    'signature': _b64Url(sig),
  };
}
