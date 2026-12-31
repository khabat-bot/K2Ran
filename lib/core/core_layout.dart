/// Layout of the caller-owned buffers shared with the Blood core.
///
/// Every value here must match the constants at the top of `core/core.blood`.
/// `abiVersion` is checked against `k2ran_version()` when the library loads.
class CoreLayout {
  CoreLayout._();

  static const int abiVersion = 3;

  static const int floatsLen = 68672;
  static const int intsLen = 6688;

  // f32 header
  static const int pfX = 0;
  static const int pfY = 1;
  static const int pfVx = 2;
  static const int pfVy = 3;
  static const int pfHp = 4;
  static const int pfMaxHp = 5;
  static const int pfFacing = 6;
  static const int pfOnGround = 7;
  static const int pfInvuln = 8;
  static const int pfFireCd = 9;
  static const int pfCoyote = 10;
  static const int pfJumpBuf = 11;
  static const int pfRoomW = 12;
  static const int pfRoomH = 13;
  static const int pfGateX = 14;
  static const int pfGateY = 15;
  static const int pfGateW = 16;
  static const int pfGateH = 17;
  static const int pfTime = 18;
  static const int pfAimX = 19;
  static const int pfAimY = 20;
  static const int pfCamX = 21;
  static const int pfCamY = 22;
  static const int pfViewW = 23;
  static const int pfViewH = 24;
  static const int pfDashCd = 25;
  static const int pfDashT = 26;
  static const int pfShake = 27;
  static const int pfMuzzle = 28;
  static const int pfBaseY = 29;

  // f32 sections
  static const int fPlatforms = 64;
  static const int maxPlatforms = 256;
  static const int platformStride = 4;
  static const double solidMinHeight = 32.0;

  static const int fEnemies = 1088;
  static const int maxEnemies = 4096;
  static const int enemyStride = 12;
  static const int efX = 0;
  static const int efY = 1;
  static const int efVx = 2;
  static const int efVy = 3;
  static const int efHp = 4;
  static const int efKind = 5;
  static const int efRadius = 6;
  static const int efFlash = 7;
  static const int efHomeX = 8;
  static const int efHomeY = 9;
  static const int efState = 10;
  static const int efTimer = 11;

  static const int fBullets = 50240;
  static const int maxBullets = 2048;
  static const int bulletStride = 6;

  static const int fParticles = 62528;
  static const int maxParticles = 1024;
  static const int particleStride = 6;

  // i64 header
  static const int piRoom = 0;
  static const int piSeed = 1;
  static const int piRng = 2;
  static const int piTick = 3;
  static const int piEnemies = 4;
  static const int piBullets = 5;
  static const int piParticles = 6;
  static const int piPlatforms = 7;
  static const int piGateOpen = 8;
  static const int piDead = 9;
  static const int piKills = 10;
  static const int piPrevBtn = 11;
  static const int piAirJumps = 12;
  static const int piDashDir = 13;
  static const int piEvents = 14;

  // Per-step event bits.
  static const int evJump = 1;
  static const int evDoubleJump = 2;
  static const int evDash = 4;
  static const int evShoot = 8;
  static const int evHit = 16;
  static const int evKill = 32;
  static const int evHurt = 64;
  static const int evGate = 128;
  static const int evDeath = 256;
  static const int evRoom = 512;
  static const int evLand = 1024;

  // Logical game viewport height; width follows the device aspect ratio.
  static const double viewHeight = 720.0;
  static const double minViewWidth = 960.0;
  static const double maxViewWidth = 2200.0;

  static const double playerHalfW = 16.0;
  static const double playerHalfH = 26.0;
  static const double baseH = 72.0;
}
