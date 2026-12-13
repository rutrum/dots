/**
 * Git gate matching logic.
 *
 * Pure functions only — no pi SDK imports — so `gate.test.ts` can run this
 * under plain node. Detects `git push` / `git commit` anywhere inside a bash
 * command: as a top-level command, nested in compound statements (&&, ||, ;,
 * pipelines, if/for/while/case, subshells, function bodies), as an argument
 * to a wrapper (`nix develop -c git commit`, `sudo git push`), inside command
 * / process substitutions, and inside shell strings (`sh -c "git commit"`).
 */

import { parse } from "unbash";

/** Git subcommands the gate guards. */
const GIT_SUBCOMMANDS = new Set(["push", "commit"]);

/** Matches `git push` / `git commit` in free text (fallback and strings). */
const GIT_GATE_REGEX = /\bgit\s+(push|commit)\b/;

/** Dequoted value of a Word, falling back to its raw text. */
function wordValue(word: unknown): string {
	if (word && typeof word === "object") {
		const w = word as { value?: unknown; text?: unknown };
		return typeof w.value === "string" ? w.value : typeof w.text === "string" ? w.text : "";
	}
	return "";
}

/** The flat word list of a Command node: the command name plus its arguments. */
function commandWords(command: { name?: unknown; prefix?: unknown[]; suffix?: unknown[] }): string[] {
	const words: string[] = [];
	if (command.name) words.push(wordValue(command.name));
	for (const prefix of command.prefix ?? []) {
		const v = wordValue((prefix as { value?: unknown })?.value);
		if (v) words.push(v);
	}
	for (const suffix of command.suffix ?? []) {
		const v = wordValue(suffix);
		if (v) words.push(v);
	}
	return words;
}

/**
 * Decide whether one `Command` node invokes `git push` / `git commit`.
 * Covers the direct form (`git commit`, `git -C repo push`) as well as
 * wrappers where git appears among the arguments (`nix develop -c git commit`,
 * `sudo git push`, `env git push`) and shell strings (`sh -c "git commit"`).
 */
function commandTriggersGate(words: string[]): boolean {
	// Direct: git <subcommand>, including flags between them (git -C repo push).
	if (words[0] === "git") {
		for (const word of words.slice(1)) {
			if (GIT_SUBCOMMANDS.has(word)) return true;
		}
	}

	// Wrapper: some argument is exactly `git` and the next word is push/commit.
	for (let i = 0; i < words.length - 1; i++) {
		if (words[i] === "git" && GIT_SUBCOMMANDS.has(words[i + 1])) return true;
	}

	// Shell string: a single argument embeds the invocation as text.
	for (const word of words) {
		if (word !== "git" && GIT_GATE_REGEX.test(word)) return true;
	}

	return false;
}

interface GateCommand {
	/** Flat word list of the first Command node that triggers the gate. */
	words: string[];
}

/**
 * Depth-first search for the first `Command` node that triggers the gate.
 * Descends into every object-valued property, so it reaches commands nested
 * in pipelines, and-or lists, compound bodies, substitutions, and so on.
 */
function findGateCommand(node: unknown): GateCommand | undefined {
	if (Array.isArray(node)) {
		for (const child of node) {
			const found = findGateCommand(child);
			if (found) return found;
		}
		return undefined;
	}
	if (!node || typeof node !== "object") return undefined;

	const record = node as Record<string, unknown>;
	if (record.type === "Command") {
		const words = commandWords(record as { name?: unknown; prefix?: unknown[]; suffix?: unknown[] });
		if (commandTriggersGate(words)) return { words };
	}
	for (const value of Object.values(record)) {
		if (value && typeof value === "object") {
			const found = findGateCommand(value);
			if (found) return found;
		}
	}
	return undefined;
}

/**
 * Recursively walk an unbash AST fragment. Rather than enumerating node types
 * by hand, descend into every object-valued property: that covers pipelines,
 * and-or lists, if/for/while/case bodies, subshells, brace groups, functions,
 * coprocs, redirects, assignment prefixes, word parts, and the nested scripts
 * of command/process substitutions.
 */
function walk(node: unknown): boolean {
	if (Array.isArray(node)) return node.some(walk);
	if (!node || typeof node !== "object") return false;

	if ((node as { type?: unknown }).type === "Command") {
		if (commandTriggersGate(commandWords(node as { name?: unknown; prefix?: unknown[]; suffix?: unknown[] }))) {
			return true;
		}
	}
	for (const value of Object.values(node as Record<string, unknown>)) {
		if (value && typeof value === "object" && walk(value)) return true;
	}
	return false;
}

/**
 * True when the bash command would run `git push` or `git commit` anywhere.
 * Falls back to a regex over the whole command when the parse throws or
 * reports errors (malformed input yields a best-effort partial AST).
 */
export function isBlockedGitCommand(command: string): boolean {
	try {
		const ast = parse(command);
		if (walk(ast)) return true;
		const errors = (ast as { errors?: unknown[] }).errors ?? [];
		if (errors.length > 0) return GIT_GATE_REGEX.test(command);
		return false;
	} catch {
		return GIT_GATE_REGEX.test(command);
	}
}

/** Collapse whitespace and truncate to `max` characters with an ellipsis. */
function truncate(text: string, max: number): string {
	const flat = text.replace(/\s+/g, " ").trim();
	return flat.length > max ? flat.slice(0, max - 1) + "\u2026" : flat;
}

/**
 * Short human-readable summary of the gated git command, for the confirm
 * dialog. Prefers the commit message (`git commit: "…"`) or the push
 * destination (`git push origin main`) over the raw command; falls back to a
 * truncated version of the command itself.
 */
export function describeGitCommand(command: string): string {
	let gate: GateCommand | undefined;
	try {
		gate = findGateCommand(parse(command));
	} catch {
		gate = undefined;
	}

	if (gate) {
		const words = gate.words;
		// Locate the `git` word whose next word is push/commit, so wrapper
		// invocations (`nix develop -c git commit -m x`) are described too.
		let start = -1;
		let subcommand = "";
		if (words[0] === "git") {
			start = 0;
		} else {
			for (let i = 0; i < words.length - 1; i++) {
				if (words[i] === "git" && GIT_SUBCOMMANDS.has(words[i + 1])) {
					start = i;
					break;
				}
			}
		}
		if (start >= 0) {
			for (let i = start + 1; i < words.length; i++) {
				if (GIT_SUBCOMMANDS.has(words[i])) {
					subcommand = words[i];
					break;
				}
			}
		}
		const rest = start >= 0 && subcommand ? words.slice(words.indexOf(subcommand, start + 1) + 1) : [];

		if (subcommand === "commit") {
			for (let i = 0; i < rest.length; i++) {
				const word = rest[i];
				if (word === "-m" || word === "--message") {
					const message = rest[i + 1];
					if (message && !message.startsWith("-")) return `git commit: \u201c${truncate(message, 100)}\u201d`;
				}
				if (word.startsWith("--message=")) {
					return `git commit: \u201c${truncate(word.slice("--message=".length), 100)}\u201d`;
				}
			}
		}
		if (subcommand === "push") {
			const refs = rest.filter((word) => !word.startsWith("-")).slice(0, 4);
			return truncate(`git push${refs.length ? " " + refs.join(" ") : ""}`, 120);
		}
	}

	return truncate(command, 120);
}
