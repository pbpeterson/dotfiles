#!/usr/bin/env node
// Switch the Claude Code account without a new browser login.
//
// Claude Code on macOS keeps the login in two places:
//   - the Keychain item "Claude Code-credentials" (the OAuth tokens), and
//   - the "oauthAccount" key in ~/.claude.json (the account profile).
// This script keeps a copy of both for each account and swaps them.
import { spawnSync } from 'node:child_process';
import {
  chmodSync,
  existsSync,
  mkdirSync,
  readFileSync,
  renameSync,
  statSync,
  writeFileSync,
} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { cancel, intro, isCancel, log, outro, select } from '@clack/prompts';

const claudeKeychainService = 'Claude Code-credentials';
const savedKeychainService = 'claude-change';
const keychainUser = os.userInfo().username;
const claudeConfigPath = path.join(os.homedir(), '.claude.json');
const storeDirectory = path.join(os.homedir(), '.config', 'claude-change');
const storePath = path.join(storeDirectory, 'accounts.json');

const usage = `Usage:
  change              Pick an account from a list.
  change <email>      Switch to the account with this email (a prefix is OK).
  change add          Save the active account, log in to a new one, save it.
  change save         Save the active account.
  change remove       Pick a saved account and forget it.
  change list         Print the saved accounts.`;

// ---------------------------------------------------------------------------
// Keychain
// ---------------------------------------------------------------------------

function readKeychain(service, account) {
  const result = spawnSync(
    'security',
    ['find-generic-password', '-s', service, '-a', account, '-w'],
    { encoding: 'utf8' },
  );
  if (result.status !== 0) return null;
  return result.stdout.replace(/\n$/, '');
}

// "security -i" cuts input lines that are longer than about 4 KB.
const securityStdinLimit = 4000;

// Send the secret as hex on stdin, so it never shows in the process list.
// A secret that is too long for stdin goes in argv. Claude Code does the same.
function writeKeychain(service, account, secret) {
  const hexSecret = Buffer.from(secret, 'utf8').toString('hex');
  const command = `add-generic-password -U -s "${service}" -a "${account}" -X ${hexSecret}\n`;
  if (command.length <= securityStdinLimit) {
    spawnSync('security', ['-i'], { input: command, encoding: 'utf8' });
  } else {
    spawnSync(
      'security',
      ['add-generic-password', '-U', '-s', service, '-a', account, '-X', hexSecret],
      { stdio: 'ignore' },
    );
  }
  // "security -i" does not report failures in its exit status. Read back.
  if (readKeychain(service, account) !== secret) {
    throw new Error(`Could not write the Keychain item "${service}".`);
  }
}

function deleteKeychain(service, account) {
  spawnSync('security', ['delete-generic-password', '-s', service, '-a', account], {
    stdio: 'ignore',
  });
}

// ---------------------------------------------------------------------------
// Files
// ---------------------------------------------------------------------------

function readJson(filePath, fallback) {
  if (!existsSync(filePath)) return fallback;
  return JSON.parse(readFileSync(filePath, 'utf8'));
}

// Write to a temporary file, then rename. A reader never sees a half file.
function writeJsonAtomic(filePath, data, mode) {
  const temporaryPath = `${filePath}.tmp.${process.pid}`;
  writeFileSync(temporaryPath, `${JSON.stringify(data, null, 2)}\n`, { mode });
  chmodSync(temporaryPath, mode);
  renameSync(temporaryPath, filePath);
}

function readStore() {
  return readJson(storePath, { accounts: [] });
}

function writeStore(store) {
  mkdirSync(storeDirectory, { recursive: true, mode: 0o700 });
  writeJsonAtomic(storePath, store, 0o600);
}

// ---------------------------------------------------------------------------
// Accounts
// ---------------------------------------------------------------------------

// The Claude Code Keychain item also holds the MCP server logins
// ("mcpOAuth"). They do not belong to an account, so keep them in place and
// swap only the "claudeAiOauth" key.
function readClaudeCredentials() {
  const secret = readKeychain(claudeKeychainService, keychainUser);
  return secret ? JSON.parse(secret) : {};
}

// The account that Claude Code uses now, or null if nobody is logged in.
function readActiveAccount() {
  const { claudeAiOauth } = readClaudeCredentials();
  const oauthAccount = readJson(claudeConfigPath, {}).oauthAccount;
  if (!claudeAiOauth || !oauthAccount?.accountUuid) return null;
  return { credentials: JSON.stringify({ claudeAiOauth }), oauthAccount };
}

// Copy the active login into its slot. Claude Code rotates the tokens, so
// do this before every switch. Otherwise the saved copy goes stale.
function saveActiveAccount() {
  const active = readActiveAccount();
  if (!active) return null;

  const { accountUuid, emailAddress } = active.oauthAccount;
  writeKeychain(savedKeychainService, accountUuid, active.credentials);

  const store = readStore();
  const entry = { id: accountUuid, email: emailAddress, oauthAccount: active.oauthAccount };
  const index = store.accounts.findIndex((account) => account.id === accountUuid);
  if (index === -1) store.accounts.push(entry);
  else store.accounts[index] = entry;
  writeStore(store);
  return entry;
}

function activateAccount(account) {
  const saved = readKeychain(savedKeychainService, account.id);
  let claudeAiOauth;
  try {
    claudeAiOauth = JSON.parse(saved).claudeAiOauth;
  } catch {
    // A missing or damaged slot. The check below reports it.
  }
  if (!claudeAiOauth) {
    throw new Error(
      `No saved login for ${account.email}. Run "change add" to log in again.`,
    );
  }
  const merged = { ...readClaudeCredentials(), claudeAiOauth };
  writeKeychain(claudeKeychainService, keychainUser, JSON.stringify(merged));

  const config = readJson(claudeConfigPath, {});
  config.oauthAccount = account.oauthAccount;
  const mode = existsSync(claudeConfigPath) ? statSync(claudeConfigPath).mode & 0o777 : 0o600;
  writeJsonAtomic(claudeConfigPath, config, mode);
}

function activeAccountId() {
  return readJson(claudeConfigPath, {}).oauthAccount?.accountUuid ?? null;
}

function describe(account) {
  const plan = account.oauthAccount.planDisplayName;
  return plan ? `${account.email} (${plan})` : account.email;
}

// ---------------------------------------------------------------------------
// Commands
// ---------------------------------------------------------------------------

async function pickAccount(message, accounts, activeId) {
  const selectedId = await select({
    message,
    initialValue: activeId ?? undefined,
    options: accounts.map((account) => ({
      value: account.id,
      label: account.email,
      hint: account.id === activeId ? 'active' : account.oauthAccount.planDisplayName,
    })),
  });
  if (isCancel(selectedId)) {
    cancel('Cancelled.');
    process.exit(0);
  }
  return accounts.find((account) => account.id === selectedId);
}

function findByEmail(accounts, query) {
  const lowerQuery = query.toLowerCase();
  const exact = accounts.find((account) => account.email.toLowerCase() === lowerQuery);
  if (exact) return exact;
  const matches = accounts.filter((account) =>
    account.email.toLowerCase().startsWith(lowerQuery),
  );
  if (matches.length === 1) return matches[0];
  const reason = matches.length === 0 ? 'No saved account matches' : 'More than one account matches';
  throw new Error(`${reason} "${query}". Run "change list".`);
}

async function commandSwitch(query) {
  saveActiveAccount();
  const { accounts } = readStore();
  if (accounts.length === 0) {
    throw new Error('No saved accounts. Run "change add" to add one.');
  }
  const activeId = activeAccountId();

  let target;
  if (query) {
    target = findByEmail(accounts, query);
  } else {
    intro('Claude account');
    target = await pickAccount('Select the account to use:', accounts, activeId);
  }

  if (target.id === activeId) {
    outro(`Already using ${describe(target)}.`);
    return;
  }
  activateAccount(target);
  outro(`Now using ${describe(target)}. Restart open Claude sessions to use it.`);
}

function commandAdd() {
  intro('Add a Claude account');
  const previous = saveActiveAccount();
  if (previous) log.info(`Saved ${describe(previous)}.`);

  // Do not use "claude auth logout" here. It can revoke the saved tokens.
  log.step('Log in with the new account in the browser.');
  const login = spawnSync('claude', ['auth', 'login'], { stdio: 'inherit' });
  if (login.status !== 0) throw new Error('The login did not complete.');

  const added = saveActiveAccount();
  if (!added) throw new Error('No account is logged in after the login.');
  outro(`Saved ${describe(added)}. It is the active account now.`);
}

function commandSave() {
  const saved = saveActiveAccount();
  if (!saved) throw new Error('No account is logged in. Run "change add".');
  console.log(`Saved ${describe(saved)}.`);
}

async function commandRemove() {
  saveActiveAccount();
  const store = readStore();
  if (store.accounts.length === 0) throw new Error('No saved accounts.');

  intro('Forget a Claude account');
  const target = await pickAccount('Select the account to forget:', store.accounts, null);
  store.accounts = store.accounts.filter((account) => account.id !== target.id);
  writeStore(store);
  deleteKeychain(savedKeychainService, target.id);

  const note = target.id === activeAccountId() ? ' It stays logged in until you switch.' : '';
  outro(`Forgot ${target.email}.${note}`);
}

function commandList() {
  saveActiveAccount();
  const activeId = activeAccountId();
  for (const account of readStore().accounts) {
    const marker = account.id === activeId ? '*' : ' ';
    console.log(`${marker} ${describe(account)}`);
  }
}

const commands = {
  add: commandAdd,
  save: commandSave,
  remove: commandRemove,
  list: commandList,
  help: () => console.log(usage),
  '--help': () => console.log(usage),
  '-h': () => console.log(usage),
};

try {
  const [argument] = process.argv.slice(2);
  const command = commands[argument];
  if (command) await command();
  else await commandSwitch(argument);
} catch (error) {
  console.error(`change: ${error.message}`);
  process.exit(1);
}
