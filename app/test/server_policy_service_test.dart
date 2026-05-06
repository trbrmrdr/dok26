import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/models/forms.dart';
import 'package:watch_guard_flutter/core/models/server_sync_state.dart';
import 'package:watch_guard_flutter/core/services/server_policy_service.dart';

void main() {
  test('disabled server notice is ignored', () {
    final result = ServerPolicyService.applyBootstrapResponse(
      prefsState: AppPrefsState.seed(),
      serverSyncState: ServerSyncState.empty(),
      response: <String, dynamic>{
        'policy': <String, dynamic>{
          'revision': 'policy-1',
          'notice': <String, dynamic>{
            'enabled': false,
            'id': 'notice-content-hash',
            'title': 'Watch Guard',
            'body': 'Message from admin',
          },
        },
      },
    );

    expect(result.notice, isNull);
    expect(result.noticeChanged, isFalse);
    expect(result.serverSyncState.lastServerNoticeId, isEmpty);
  });

  test('enabled server notice is returned without marking it shown', () {
    final result = ServerPolicyService.applyBootstrapResponse(
      prefsState: AppPrefsState.seed(),
      serverSyncState: ServerSyncState.empty(),
      response: <String, dynamic>{
        'policy': <String, dynamic>{
          'revision': 'policy-1',
          'notice': <String, dynamic>{
            'enabled': true,
            'id': 'notice-content-hash',
            'title': 'Watch Guard',
            'body': 'Message from admin',
          },
        },
      },
    );

    expect(result.notice?.id, 'notice-content-hash');
    expect(result.noticeChanged, isTrue);
    expect(result.serverSyncState.lastServerNoticeId, isEmpty);
  });

  test('legacy server notice without enabled flag is ignored', () {
    final result = ServerPolicyService.applyBootstrapResponse(
      prefsState: AppPrefsState.seed(),
      serverSyncState: ServerSyncState.empty(),
      response: <String, dynamic>{
        'policy': <String, dynamic>{
          'revision': 'policy-1',
          'notice': <String, dynamic>{
            'id': 'notice-content-hash',
            'title': 'Watch Guard',
            'body': 'Old preset message',
          },
        },
      },
    );

    expect(result.notice, isNull);
    expect(result.noticeChanged, isFalse);
  });

  test('already handled server notice is not returned again', () {
    final result = ServerPolicyService.applyBootstrapResponse(
      prefsState: AppPrefsState.seed(),
      serverSyncState: ServerSyncState.empty().copyWith(
        lastServerNoticeId: 'notice-content-hash',
      ),
      response: <String, dynamic>{
        'policy': <String, dynamic>{
          'revision': 'policy-1',
          'notice': <String, dynamic>{
            'enabled': true,
            'id': 'notice-content-hash',
            'title': 'Watch Guard',
            'body': 'Message from admin',
          },
        },
      },
    );

    expect(result.notice, isNull);
    expect(result.noticeChanged, isFalse);
  });
}
