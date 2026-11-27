// Pomwik App Rescue: turn a rescue-baseline.sh output into
//   --estimate : internal time estimate (hours per item, total, 1.5x stop line). Never send to a client.
//   --client   : short pre-diagnostic in plain French for a non-technical client (no hours, no prices).
// Usage: node rescue-report.cjs baseline.md --estimate|--client > out.md
// Hours are first guesses (27 Nov 2026), to recalibrate with the measured bench hours in RESCUE-LOG.md.
const fs = require('fs');
const [file, mode = '--estimate'] = process.argv.slice(2);
if (!file) { console.error('usage: node rescue-report.cjs baseline.md --estimate|--client'); process.exit(1); }
const md = fs.readFileSync(file, 'utf8');
const has = re => re.test(md);
const grab = (re, i = 1) => { const m = md.match(re); return m ? m[i] : null; };
const num = s => (s ? Number(s) : 0);
const row = k => grab(new RegExp('^\\| ' + k + '[^|]*\\| (.*) \\|$', 'm'));

const name = grab(/^# Baseline (.*?):/m) || 'app';
const light = grab(/^\*\*(GREEN|ORANGE|RED)\*\*$/m) || '?';
const reasons = [...md.matchAll(/^- (GREEN|ORANGE|RED): (.*)$/gm)].map(m => m[2]);
const sdk = num(grab(/^- Expo SDK (\d+)/m));
const majors = sdk && sdk < 55 ? 55 - sdk : 0;
const tsErr = num(grab(/^\| typecheck \| FAIL[^,]*, (\d+) errors/m));
const lintErr = num(grab(/^\| lint \| FAIL[^,]*, \d+ problems? \((\d+) errors?/m));
const auditRow = grab(/^\| (?:npm|yarn|pnpm) audit.*$/m, 0) || '';
const auditHigh = num((auditRow.match(/(\d+) high/i) || [])[1]) + num((auditRow.match(/(\d+) critical/i) || [])[1]);
const tests = num(grab(/^\| Test files \| (\d+)/m));
const build = row('build') || '';
const blank = has(/^\| smoke[^|]*\| BLANK PAGE/m);
const noEnv = has(/no \.env|no \.env\.example/);
const hardSupa = has(/hardcoded Supabase URL/);
const secrets = (md.match(/^- (possible secret|committed sensitive file): /gm) || []).length;
const rlsGap = has(/some tables may lack RLS|RLS disabled in|policy using \(true\)|service_role outside edge functions/);
const oldMods = has(/removed or unmaintained Expo\/RN module/);
const services = (grab(/^- external services the app depends on: (.*?) \(/m) || '').split(' ').filter(Boolean);
const mobile = has(/^- Android package:/m);
const noIos = has(/no iOS bundleIdentifier/);
const lowTarget = has(/is below the Play minimum/);
const boost = has(/dead mirror/);
const media = has(/granular media permissions/);
const faceid = has(/NSFaceIDUsageDescription/);
const iosLocal = row('iOS local build possible');

if (mode === '--estimate') {
  const items = [];
  const add = (lo, hi, what) => items.push([lo, hi, what]);
  add(1.5, 2.5, 'intake, plan, final baseline, reviewer pass, client report');
  if (majors) add(majors * 1, majors * 2, `Expo SDK ${sdk} -> 55 upgrade (${majors} majors, one at a time)`);
  if (lowTarget && !majors) add(1, 2, 'raise Android targetSdk to the Play minimum');
  if (boost) add(0.5, 2, 'dead boost mirror on local Android build (or build with EAS)');
  if (oldMods) add(2, 5, 'replace removed/unmaintained modules');
  if (media) add(1, 2, 'Android 13+ media permissions + Play declaration');
  if (faceid) add(0.25, 0.5, 'iOS Face ID usage text');
  if (noIos) add(1, 3, 'first iOS setup (bundle id, EAS credentials), Apple review delay not included');
  if (tsErr) add(Math.max(0.25, tsErr * 0.1), Math.max(0.5, tsErr * 0.25), `${tsErr} TypeScript error${tsErr > 1 ? 's' : ''}`);
  if (lintErr) add(lintErr * 0.03, lintErr * 0.08, `${lintErr} lint errors`);
  if (auditHigh) add(majors ? 0.5 : 1, auditHigh > 20 ? 6 : 3, `${auditHigh} high/critical vulnerabilities${majors ? ' (most go away with the SDK upgrade)' : ''}`);
  if (/FAIL/.test(build)) add(1, 4, 'build fails');
  if (noEnv || blank) add(1, 2, 'dev backend + .env so the app starts (blank page today)');
  if (hardSupa) add(0.5, 1, 'move hardcoded Supabase URL to env');
  if (rlsGap) add(1, 3, 'Supabase RLS / service_role review');
  if (secrets) add(1, 2, 'remove committed secrets (client rotates keys)');
  if (!tests) add(2, 4, 'first smoke tests (none today)');
  if (services.length) add(0.5 * services.length, 1 * services.length, `configure external services: ${services.join(', ')}`);
  const lo = items.reduce((s, i) => s + i[0], 0), hi = items.reduce((s, i) => s + i[1], 0);
  const r = n => (Math.round(n * 4) / 4).toString();
  console.log(`# Estimate ${name} (internal, never send to the client)\n`);
  console.log(`Traffic light: **${light}**${reasons.length ? ' (' + reasons.join('; ') + ')' : ''}\n`);
  console.log('| Hours | Item |\n|---|---|');
  items.forEach(([a, b, w]) => console.log(`| ${r(a)}-${r(b)} | ${w} |`));
  console.log(`| **${r(lo)}-${r(hi)}** | **total** |\n`);
  console.log(`Stop and ask Firas at **${r(hi * 1.5)} h** (1.5x the high estimate).`);
  if (light === 'RED') console.log('\nRED: do not quote a fixed price. Refuse or ask Firas.');
  else if (light === 'ORANGE') console.log('\nORANGE: quote the diagnostic first; fixed price only after measuring.');
  console.log('\nNot counted: store review delays, store and Apple/Google account fees, client-side key rotation, real-device QA beyond smoke tests.');
  console.log('First-guess hours (27 Nov 2026): replace with measured bench hours once W1/M1 timed runs exist.');
  process.exit(0);
}

// --client: plain French, short, no jargon, no hours, no prices. Firas reads it before sending.
const ok = [], ko = [], toi = [], pasVu = [];
if (/OK/.test(row('install') || '')) ok.push('Le code s’installe correctement.');
if (/^OK/.test(build)) ok.push('L’application se construit sans erreur.');
if (/FAIL/.test(build)) ko.push('L’application ne se construit plus : il faut la réparer avant toute publication.');
if (/OK/.test(row('expo export') || '')) ok.push('Le code de l’application mobile se compile.');
if (/^OK, 0 errors/.test(row('typecheck') || '')) ok.push('Aucune erreur de type dans le code.');
if (tsErr) ko.push(`${tsErr} erreur${tsErr > 1 ? 's' : ''} dans le code, détectée${tsErr > 1 ? 's' : ''} automatiquement.`);
if (lintErr) ko.push(`${lintErr} problèmes de qualité du code signalés par les outils automatiques.`);
if (auditHigh > 50) ko.push('De nombreuses failles de sécurité connues (plus de 50, importantes ou critiques) dans les briques utilisées par l’application.');
else if (auditHigh) ko.push(`${auditHigh} failles de sécurité connues dans les briques utilisées par l’application (importantes ou critiques).`);
if (majors) ko.push(`L’application repose sur une version ancienne d’Expo (${sdk}), ${majors} versions en retard. Il faut la mettre à jour pour qu’elle soit encore acceptée par les stores.`);
if (lowTarget) ko.push('Google Play refuse aujourd’hui les mises à jour de cette application : la version Android visée est trop ancienne.');
if (oldMods) ko.push('Certaines briques utilisées n’existent plus ou ne sont plus maintenues : il faudra les remplacer.');
if (media) ko.push('L’accès aux photos et fichiers doit être adapté aux règles récentes d’Android et de Google Play.');
if (noIos) ko.push('L’application n’a jamais été préparée pour l’App Store : la première publication iOS est à mettre en place.');
if (blank || noEnv) ko.push('Sans sa base de données de test, l’application affiche une page blanche : il faut un environnement de test pour la vérifier.');
if (hardSupa) ko.push('L’adresse de la base de données est écrite en dur dans le code et pointe vers un projet qui n’est peut-être pas le vôtre.');
if (rlsGap) ko.push('Les règles qui protègent les données de chaque utilisateur sont à vérifier.');
if (secrets) ko.push('Des clés secrètes semblent présentes dans le code : il faudra les changer.');
if (!tests) ko.push('Il n’y a aucun test automatique : nous en ajoutons avant de modifier quoi que ce soit.');
toi.push('Un accès au code (invitation GitHub ou archive).');
if (mobile) toi.push('Les comptes Apple Developer et Google Play à votre nom, et un accès à votre compte Expo si vous en avez un.');
if (noEnv || blank || hardSupa || rlsGap) toi.push('Un projet Supabase de test à votre nom (pas celui de production).');
if (services.length) toi.push(`Des clés de test pour les services utilisés : ${services.join(', ')}.`);
pasVu.push(mobile ? 'Le fonctionnement sur un vrai téléphone.' : 'Le parcours complet dans un navigateur, avec de vraies données.');
if (mobile) pasVu.push('La validation par Apple et Google, qui dépend d’eux.');
if (mobile && iosLocal === 'no') pasVu.push('La version iPhone : elle sera construite avec le service Expo (EAS) sur votre compte.');
if (services.length || noEnv || blank) pasVu.push('Les fonctions qui dépendent de vos comptes et services externes.');
const verdict = { GREEN: 'Nous pouvons reprendre cette application.', ORANGE: 'Nous pouvons reprendre cette application, après un diagnostic plus poussé pour chiffrer le travail.', RED: 'Nous ne pouvons pas reprendre cette application dans de bonnes conditions.' }[light] || 'Analyse incomplète.';
const L = a => a.map(x => '- ' + x).join('\n');
console.log(`# Pré-diagnostic de votre application\n\n_${new Date().toISOString().slice(0, 10)} · analyse automatique du code, relue par Pomwik_\n`);
console.log(`**${verdict}**\n`);
if (ok.length) console.log(`## Ce qui fonctionne\n${L(ok)}\n`);
if (ko.length) console.log(`## Ce qui bloque\n${L(ko)}\n`);
console.log(`## Ce qu’il nous faut de votre côté\n${L(toi)}\n`);
console.log(`## Ce que cette analyse ne vérifie pas\n${L(pasVu)}\n`);
console.log('Nous ne touchons jamais à votre application en production. Le devis suit ce pré-diagnostic.');
