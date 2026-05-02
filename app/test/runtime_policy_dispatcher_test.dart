import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/runtime/runtime_policy_dispatcher.dart';

void main() {
  test('policy dispatcher schedules enabled due modules by runtime priority',
      () {
    final decision = RuntimePolicyDispatcher.decide(
      const <RuntimeModulePolicyRequest>[
        RuntimeModulePolicyRequest(
          module: 'upload',
          step: RuntimePolicyStep.uploadPending,
          supported: true,
          enabled: true,
          due: true,
        ),
        RuntimeModulePolicyRequest(
          module: 'gps',
          step: RuntimePolicyStep.captureGps,
          supported: true,
          enabled: true,
          due: true,
        ),
        RuntimeModulePolicyRequest(
          module: 'watch',
          step: RuntimePolicyStep.refreshWatch,
          supported: true,
          enabled: true,
          due: false,
        ),
      ],
    );

    expect(
      decision.steps.map((item) => item.step).toList(growable: false),
      <RuntimePolicyStep>[
        RuntimePolicyStep.captureGps,
        RuntimePolicyStep.uploadPending,
      ],
    );
    expect(decision.requests.last.decisionStatus, 'fresh');
  });

  test('policy dispatcher does not schedule blocked requests', () {
    final decision = RuntimePolicyDispatcher.decide(
      const <RuntimeModulePolicyRequest>[
        RuntimeModulePolicyRequest(
          module: 'gps',
          step: RuntimePolicyStep.captureGps,
          supported: true,
          enabled: true,
          due: true,
          blocked: true,
          reason: 'location_permission_missing',
        ),
        RuntimeModulePolicyRequest(
          module: 'upload',
          step: RuntimePolicyStep.uploadPending,
          supported: true,
          enabled: true,
          due: true,
        ),
      ],
    );

    expect(decision.requests.first.decisionStatus, 'blocked');
    expect(
      decision.steps.map((item) => item.step).toList(growable: false),
      <RuntimePolicyStep>[RuntimePolicyStep.uploadPending],
    );
  });
}
