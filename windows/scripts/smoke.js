// Runs the app in smoke-test mode (hidden windows, temporary data) and passes on its exit code.
const { spawnSync } = require('child_process');
const electron = require('electron');

const result = spawnSync(electron, ['.'], {
  cwd: require('path').join(__dirname, '..'),
  stdio: 'inherit',
  env: { ...process.env, STICKYTASKS_SMOKE: '1', ELECTRON_ENABLE_LOGGING: '0' },
});
process.exit(result.status ?? 1);
