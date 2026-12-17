import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

/// 앱 잠금 단계.
enum LockLevel {
  /// 0단계: 잠금 없음.
  none,

  /// 1단계: 통정시 탭(과 그 안의 메뉴 화면)에 들어갈 때 인증.
  tis,

  /// 2단계: 앱을 켤 때 인증.
  app,
}

// ── 순수 규칙 (test/app_lock_test.dart) ───────────────────────────────

class LockPolicy {
  const LockPolicy._();

  /// 이만큼 넘게 앱 밖에 있다 오면 다시 잠근다. 지문 창·파일 선택·Certpia
  /// 이동처럼 잠깐 나갔다 오는 경우까지 매번 잠그면 쓸 수가 없다.
  static const relockAfter = Duration(minutes: 1);

  static const pinLength = 4;
  static const maxAttempts = 5;
  static const cooldown = Duration(seconds: 30);

  static bool shouldRelock(DateTime? pausedAt, DateTime now) =>
      pausedAt != null && now.difference(pausedAt) >= relockAfter;

  static bool isValidPin(String pin) => RegExp(r'^\d{4}$').hasMatch(pin);

  /// 통정시 탭에서 여는 메뉴 화면들. 탭 자체(`/academic`)는 탭 자리에서
  /// 잠금 화면을 보여주므로 여기 넣지 않는다(넣으면 되돌려 보낼 곳이 없다).
  static const tisMenuPrefixes = [
    '/catalog',
    '/sugang',
    '/janghak',
    '/haksaeng',
    '/dorm',
  ];

  static bool isTisMenuLocation(String path) =>
      tisMenuPrefixes.any((p) => path == p || path.startsWith('$p/'));
}

String newPinSalt() {
  final r = Random.secure();
  return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
}

String hashPin(String pin, String salt) =>
    sha256.convert(utf8.encode('$salt:$pin')).toString();

/// 연속 실패 기록. [LockPolicy.maxAttempts] 번 틀리면 [LockPolicy.cooldown] 동안 막는다.
class PinAttempts {
  const PinAttempts({this.failures = 0, this.blockedUntil});

  final int failures;
  final DateTime? blockedUntil;

  int get remaining => LockPolicy.maxAttempts - failures;

  bool isBlocked(DateTime now) =>
      blockedUntil != null && now.isBefore(blockedUntil!);

  PinAttempts fail(DateTime now) {
    final f = failures + 1;
    if (f >= LockPolicy.maxAttempts) {
      return PinAttempts(blockedUntil: now.add(LockPolicy.cooldown));
    }
    return PinAttempts(failures: f, blockedUntil: blockedUntil);
  }
}

// ── 저장 ──────────────────────────────────────────────────────────────

class LockConfig {
  const LockConfig({
    this.level = LockLevel.none,
    this.hasPin = false,
    this.biometric = false,
  });

  final LockLevel level;
  final bool hasPin;

  /// 사용자가 지문 사용을 켰는지 (기기가 지원하는지는 따로 본다).
  final bool biometric;
}

/// PIN 은 **해시만** 보안 저장소에 둔다. 4자리라 해시가 새면 금방 풀리므로
/// 원본 보호는 저장소(Keystore/Keychain)에 기댄다.
class AppLockStore {
  AppLockStore([FlutterSecureStorage? storage])
    : _s =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  final FlutterSecureStorage _s;

  static const _kLevel = 'knut.lock.level';
  static const _kHash = 'knut.lock.pinHash';
  static const _kSalt = 'knut.lock.pinSalt';
  static const _kBio = 'knut.lock.biometric';

  Future<LockConfig> read() async {
    final level = int.tryParse(await _s.read(key: _kLevel) ?? '') ?? 0;
    final hash = await _s.read(key: _kHash);
    return LockConfig(
      level: LockLevel.values[level.clamp(0, LockLevel.values.length - 1)],
      hasPin: hash != null && hash.isNotEmpty,
      biometric: await _s.read(key: _kBio) == '1',
    );
  }

  Future<void> setLevel(LockLevel level) =>
      _s.write(key: _kLevel, value: '${level.index}');

  Future<void> setPin(String pin) async {
    final salt = newPinSalt();
    await _s.write(key: _kSalt, value: salt);
    await _s.write(key: _kHash, value: hashPin(pin, salt));
  }

  Future<bool> verifyPin(String pin) async {
    final salt = await _s.read(key: _kSalt);
    final hash = await _s.read(key: _kHash);
    if (salt == null || hash == null) return false;
    return hashPin(pin, salt) == hash;
  }

  Future<void> setBiometric(bool on) =>
      _s.write(key: _kBio, value: on ? '1' : '0');

  Future<void> clear() async {
    for (final k in [_kLevel, _kHash, _kSalt, _kBio]) {
      await _s.delete(key: k);
    }
  }
}

// ── 상태 ──────────────────────────────────────────────────────────────

enum PinResult { ok, wrong, blocked }

class AppLockState {
  const AppLockState({
    this.ready = false,
    this.config = const LockConfig(),
    this.unlocked = false,
    this.attempts = const PinAttempts(),
    this.biometricAvailable = false,
  });

  /// 설정을 읽었는지. 읽기 전에는 2단계일 수도 있으니 화면을 가린다.
  final bool ready;
  final LockConfig config;

  /// 이번에 인증을 통과했는지. 1분 넘게 앱 밖에 있으면 다시 false.
  final bool unlocked;
  final PinAttempts attempts;

  /// 기기에 지문(iOS Face ID/Touch ID)이 등록돼 있는지.
  final bool biometricAvailable;

  bool get appLocked => config.level == LockLevel.app && !unlocked;
  bool get tisLocked => config.level == LockLevel.tis && !unlocked;
  bool get canUseBiometric => config.biometric && biometricAvailable;

  AppLockState copyWith({
    bool? ready,
    LockConfig? config,
    bool? unlocked,
    PinAttempts? attempts,
    bool? biometricAvailable,
  }) => AppLockState(
    ready: ready ?? this.ready,
    config: config ?? this.config,
    unlocked: unlocked ?? this.unlocked,
    attempts: attempts ?? this.attempts,
    biometricAvailable: biometricAvailable ?? this.biometricAvailable,
  );
}

class AppLockController extends Notifier<AppLockState> {
  final _auth = LocalAuthentication();
  DateTime? _pausedAt;

  /// 지문 창이 떠 있는 동안의 앱 전환은 "밖에 나감"으로 치지 않는다.
  bool _authenticating = false;

  AppLockStore get _store => ref.read(appLockStoreProvider);

  @override
  AppLockState build() {
    scheduleMicrotask(load);
    return const AppLockState();
  }

  Future<void> load() async {
    final config = await _store.read();
    final bio = await _biometricAvailable();
    state = state.copyWith(
      ready: true,
      config: config,
      biometricAvailable: bio,
    );
  }

  Future<bool> _biometricAvailable() async {
    try {
      return await _auth.isDeviceSupported() &&
          await _auth.canCheckBiometrics &&
          (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// 지문(생체) 인증. 성공이면 true. 취소·실패·잠김은 false → PIN 으로.
  Future<bool> verifyBiometric({String reason = '잠금을 해제하려면 인증해 주세요'}) async {
    if (!state.biometricAvailable) return false;
    _authenticating = true;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: '생체 인증',
            biometricHint: '등록된 지문이나 얼굴로 인증해 주세요',
            cancelButton: 'PIN 입력',
          ),
          IOSAuthMessages(cancelButton: 'PIN 입력'),
        ],
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } on PlatformException catch (e) {
      if (kDebugMode) debugPrint('[lock] 지문 인증 실패: ${e.code} ${e.message}');
      return false;
    } finally {
      _authenticating = false;
      _pausedAt = null;
    }
  }

  Future<PinResult> verifyPin(String pin) async {
    final now = DateTime.now();
    if (state.attempts.isBlocked(now)) return PinResult.blocked;
    if (await _store.verifyPin(pin)) {
      state = state.copyWith(attempts: const PinAttempts());
      return PinResult.ok;
    }
    final next = state.attempts.fail(now);
    state = state.copyWith(attempts: next);
    return next.isBlocked(now) ? PinResult.blocked : PinResult.wrong;
  }

  void markUnlocked() => state = state.copyWith(unlocked: true);

  void onPaused() {
    if (_authenticating) return;
    _pausedAt ??= DateTime.now();
  }

  void onResumed() {
    if (_authenticating) return;
    if (state.config.level != LockLevel.none &&
        LockPolicy.shouldRelock(_pausedAt, DateTime.now())) {
      state = state.copyWith(unlocked: false);
    }
    _pausedAt = null;
  }

  /// 설정 화면에서 단계를 바꾼다. 사용자가 방금 확인했으므로 풀린 상태로 둔다.
  /// 0단계로 내리면 PIN·지문 설정까지 지운다.
  Future<void> setLevel(
    LockLevel level, {
    String? newPin,
    bool? biometric,
  }) async {
    if (level == LockLevel.none) {
      await _store.clear();
    } else {
      if (newPin != null) await _store.setPin(newPin);
      if (biometric != null) await _store.setBiometric(biometric);
      await _store.setLevel(level);
    }
    state = state.copyWith(
      config: await _store.read(),
      unlocked: true,
      attempts: const PinAttempts(),
    );
  }

  Future<void> changePin(String pin) async {
    await _store.setPin(pin);
    state = state.copyWith(config: await _store.read());
  }

  Future<void> setBiometric(bool on) async {
    await _store.setBiometric(on);
    state = state.copyWith(config: await _store.read());
  }

  /// PIN 을 잊었을 때·로그아웃할 때. 잠금 설정을 모두 지운다.
  Future<void> reset() async {
    await _store.clear();
    state = state.copyWith(
      config: const LockConfig(),
      unlocked: false,
      attempts: const PinAttempts(),
    );
  }
}

final appLockStoreProvider = Provider<AppLockStore>((_) => AppLockStore());

final appLockProvider = NotifierProvider<AppLockController, AppLockState>(
  AppLockController.new,
);
