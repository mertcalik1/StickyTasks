// Runs after `npm install`. Electron's own install step unpacks its download with the
// `extract-zip` package, which on new Node versions (seen on Node 26) stops after the first
// file without reporting an error, leaving `node_modules/electron/dist` without electron.exe.
// If that happened, unpack the same checksum-verified download with the system's own unzip tool.
const { spawnSync } = require('child_process');
const fs = require('fs');
const path = require('path');

if (process.env.ELECTRON_SKIP_BINARY_DOWNLOAD) process.exit(0);

const electronDir = path.dirname(require.resolve('electron/package.json'));
const { version } = require(path.join(electronDir, 'package.json'));
const distDir = path.join(electronDir, 'dist');
const binaryName = {
  win32: 'electron.exe',
  darwin: 'Electron.app/Contents/MacOS/Electron',
}[process.platform] || 'electron';

function isInstalled() {
  try {
    const found = fs.readFileSync(path.join(distDir, 'version'), 'utf8').trim().replace(/^v/, '');
    return found === version && fs.existsSync(path.join(distDir, binaryName));
  } catch {
    return false;
  }
}

async function main() {
  if (isInstalled()) return;
  console.log(`Electron ${version} was not unpacked by npm; unpacking it now...`);

  const { downloadArtifact } = require(require.resolve('@electron/get', { paths: [electronDir] }));
  const zipPath = await downloadArtifact({
    version,
    artifactName: 'electron',
    checksums: require(path.join(electronDir, 'checksums.json')),
    platform: process.platform,
    arch: process.arch,
  });

  fs.rmSync(distDir, { recursive: true, force: true });
  fs.mkdirSync(distDir, { recursive: true });
  // Windows 10+ ships a `tar` that reads zip files; macOS and Linux have `unzip`.
  const [tool, args] = process.platform === 'win32'
    ? ['tar', ['-xf', zipPath, '-C', distDir]]
    : ['unzip', ['-q', '-o', zipPath, '-d', distDir]];
  const result = spawnSync(tool, args, { stdio: 'inherit' });
  if (result.status !== 0) throw new Error(`${tool} could not unpack ${zipPath}`);

  const typings = path.join(distDir, 'electron.d.ts');
  if (fs.existsSync(typings)) fs.renameSync(typings, path.join(electronDir, 'electron.d.ts'));
  fs.writeFileSync(path.join(electronDir, 'path.txt'), binaryName);

  if (!isInstalled()) throw new Error('Electron is still missing after unpacking.');
  console.log('Electron is ready.');
}

main().catch((err) => {
  console.error(`Could not set up Electron: ${err.message}`);
  process.exit(1);
});
