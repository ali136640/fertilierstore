const sharp = require('sharp');
const bg = { r: 6, g: 78, b: 59, alpha: 1 };

(async () => {
  await sharp('assets/icon-source.png')
    .resize(1024, 1024, { fit: 'contain', background: bg })
    .png()
    .toFile('assets/icon.png');

  const mid = await sharp('assets/icon-source.png')
    .resize(640, 640, { fit: 'contain', background: bg })
    .png()
    .toBuffer();

  await sharp(mid)
    .extend({ top: 1046, bottom: 1046, left: 1046, right: 1046, background: bg })
    .png()
    .toFile('assets/splash.png');

  console.log('icon + splash prepared');
})().catch((e) => {
  console.error('icon prep failed: ' + e.message);
  process.exit(1);
});
