import '../models/flash_message.dart';
import '../models/forms.dart';

class ProfileLayerContext {
  const ProfileLayerContext({
    required this.readPrefsState,
    required this.writePrefsState,
    required this.restartCollectionLoops,
    required this.commit,
  });

  final AppPrefsState Function() readPrefsState;
  final void Function(AppPrefsState nextState) writePrefsState;
  final void Function() restartCollectionLoops;
  final void Function(String message, {FlashTone tone}) commit;
}

class ProfileLayer {
  ProfileLayer._();

  static void updateControlForm(
    ProfileLayerContext context,
    ControlForm next,
  ) {
    context.writePrefsState(
      context.readPrefsState().copyWith(controlForm: next),
    );
    context.commit('Профиль носителя обновлён.');
  }

  static void updateTrustForm(
    ProfileLayerContext context,
    TrustForm next,
  ) {
    context.writePrefsState(
      context.readPrefsState().copyWith(trustForm: next),
    );
    context.commit('Права доверенного лица обновлены.');
  }

  static void updateSettings(
    ProfileLayerContext context,
    AppSettings next,
  ) {
    context.writePrefsState(
      context.readPrefsState().copyWith(settings: next),
    );
    context.restartCollectionLoops();
    context.commit('Настройки приложения сохранены.');
  }
}
