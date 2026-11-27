// Pomwik App Rescue: compare two rescue-baseline.sh outputs (before / after a rescue).
// Usage: node rescue-compare.cjs before.md after.md            -> table + WORSE lines, exit 1 if anything got worse
//        node rescue-compare.cjs before.md after.md --client   -> "what we fixed" list in plain French for the delivery note
const fs = require('fs');
const [a, b, mode] = process.argv.slice(2);
if (!a || !b) { console.error('usage: node rescue-compare.cjs before.md after.md [--client]'); process.exit(2); }
const parse = f => {
  const md = fs.readFileSync(f, 'utf8');
  const row = k => { const m = md.match(new RegExp('^\\| (?:' + k + ')[^|]*\\| (.*)$', 'm')); return m ? m[1].replace(/\s*\|\s*$/, '') : ''; };
  const n = (s, re) => { const m = s.match(re); return m ? Number(m[1]) : null; };
  const audit = row('npm audit|yarn audit|pnpm audit');
  const hi = n(audit, /(\d+) high/i), cr = n(audit, /(\d+) critical/i);
  return {
    light: (md.match(/^\*\*(GREEN|ORANGE|RED)\*\*$/m) || [])[1] || '?',
    sdk: n(md, /^- Expo SDK (\d+)/m),
    install: /OK/.test(row('install')) ? 1 : row('install') ? 0 : null,
    build: /^OK/.test(row('build')) ? 1 : row('build') ? 0 : null,
    ts: /^OK/.test(row('typecheck')) ? 0 : n(row('typecheck'), /(\d+) errors/),
    lint: /^OK/.test(row('lint')) ? 0 : n(row('lint'), /\((\d+) errors?/),
    vulns: hi === null && cr === null ? (/^0 vulnerab|found 0/.test(audit) ? 0 : null) : (hi || 0) + (cr || 0),
    doctor: n(row('expo-doctor'), /(\d+)\/\d+ checks passed/),
    tests: n(md, /^\| Test files \| (\d+)/m),
    smoke: /BLANK/.test(row('smoke')) ? 0 : /OK/.test(row('smoke')) ? 1 : null,
    traps: (md.split('## Known traps')[1] || '').split('\n').filter(l => l.startsWith('- ')).length,
  };
};
const A = parse(a), B = parse(b);
// [key, label, higher is better?, client sentence when better]
const checks = [
  ['install', 'install OK', true, null],
  ['build', 'build OK', true, 'L’application se construit de nouveau.'],
  ['ts', 'TypeScript errors', false, 'Les erreurs du code détectées automatiquement sont corrigées.'],
  ['lint', 'lint errors', false, 'Les problèmes de qualité du code signalés par les outils sont corrigés.'],
  ['vulns', 'high+critical vulnerabilities', false, 'Les failles de sécurité connues dans les briques utilisées sont corrigées.'],
  ['doctor', 'expo-doctor checks passed', true, 'La configuration Expo est remise en ordre.'],
  ['sdk', 'Expo SDK', true, 'L’application passe sur une version récente d’Expo, acceptée par les stores.'],
  ['tests', 'test files', true, 'Des tests automatiques protègent maintenant les parcours principaux.'],
  ['smoke', 'page renders', true, 'L’application s’affiche de nouveau (plus de page blanche).'],
  ['traps', 'known traps', false, null],
];
const rank = { RED: 0, ORANGE: 1, GREEN: 2, '?': -1 };
let worse = 0; const lines = [], client = [];
for (const [k, label, up, fr] of checks) {
  const x = A[k], y = B[k];
  if (x === null && y === null) continue;
  let v = 'same';
  if (x === null || y === null) v = y === null ? 'NOT RUN after' : 'new';
  else if (x !== y) v = (y > x) === up ? 'better' : 'WORSE';
  if (v === 'WORSE' || v === 'NOT RUN after') worse++;
  if (v === 'better' && fr) client.push(fr);
  lines.push(`| ${label} | ${x ?? '-'} | ${y ?? '-'} | ${v} |`);
}
const lv = rank[B.light] < rank[A.light] ? 'WORSE' : rank[B.light] > rank[A.light] ? 'better' : 'same';
if (lv === 'WORSE') worse++;
if (mode === '--client') {
  console.log('## Ce que nous avons corrigé\n' + (client.length ? client.map(c => '- ' + c).join('\n') : '- (rien de mesurable automatiquement : voir le détail de la livraison)'));
  process.exit(0);
}
console.log('| Check | Before | After | |\n|---|---|---|---|');
console.log(`| traffic light | ${A.light} | ${B.light} | ${lv} |`);
lines.forEach(l => console.log(l));
console.log(worse ? `\n**${worse} check(s) worse or not re-run: do not deliver before fixing or explaining them in RESCUE-LOG.md.**` : '\nNothing got worse.');
process.exit(worse ? 1 : 0);
