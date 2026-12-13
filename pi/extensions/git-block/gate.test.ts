/**
 * Tests for gate.ts — run with plain node (v23+ strips types natively):
 *
 *     node gate.test.ts
 *
 * Every MUST_CATCH command must be flagged by isBlockedGitCommand; every
 * MUST_PASS command must not be. A few deliberate false positives (harmless
 * over-prompting) are listed in the catch list with comments.
 */

import { describeGitCommand, isBlockedGitCommand } from "./gate.ts";

const MUST_CATCH: Array<[string, string]> = [
	// Bare commands
	["git commit -m \"add feature\"", "bare commit"],
	["git push", "bare push"],
	["git push origin main", "push with remote"],
	["git -C /repo commit -m x", "flags between git and subcommand"],
	["git 'commit' -m x", "quoted subcommand"],
	["git \"push\" --force", "double-quoted subcommand"],

	// Compound commands (the regression that broke the gate)
	["cd /home/rutrum/dots && git add -A && git commit -m x", "and-or chain"],
	["cd repo && git commit", "cd && commit"],
	["git add -A; git commit -m x", "semicolon list"],
	["git add -A && git push || echo failed", "and-or with ||"],
	["git commit -m x | tee /tmp/log", "pipeline"],
	["git commit -m x &", "background"],
	["time git push", "time keyword"],
	["! git push", "negated pipeline"],

	// Wrapper commands (the other regression)
	["nix develop -c git commit -m x", "nix develop wrapper"],
	["nix develop -c git add -A ':!pi' && nix develop -c git commit -m x", "nix develop chain"],
	["sudo git push", "sudo wrapper"],
	["env git commit", "env wrapper"],
	["xargs -0 git commit", "xargs wrapper"],
	["nohup git push &", "nohup wrapper"],

	// Shell strings
	["sh -c \"git commit -m x\"", "sh -c double quotes"],
	["bash -c 'git push'", "bash -c single quotes"],

	// Substitutions and compound bodies
	["echo $(git commit -m x)", "command substitution"],
	["echo \"$(git push)\"", "command substitution in double quotes"],
	["diff <(git show) <(cat <(git commit -m x))", "process substitution"],
	["X=$(git commit -m x)", "assignment with substitution"],
	["(git commit -m x)", "subshell"],
	["{ git commit -m x; }", "brace group"],
	["if true; then git commit; fi", "if body"],
	["for f in *; do git add \"$f\"; git commit; done", "for body"],
	["while read line; do git push; done < list", "while body"],
	["case $1 in *) git commit;; esac", "case body"],
	["f() { git push; }; f", "function definition"],
	["coproc git push", "coproc"],

	// Multi-line scripts
	["git add -A\ngit commit -m x", "multi-line script"],

	// Malformed input must fall back to the regex
	["git commit -m \"unterminated", "unterminated quote"],
	["git push &&", "trailing operator"],

	// Accepted false positives (safe side)
	["echo \"run git push now\"", "text mentions git push"],
	["grep \"git commit\" notes.txt", "grep pattern"],
];

const MUST_PASS: Array<[string, string]> = [
	["git status", "read-only git"],
	["git add -A", "staging only"],
	["git log --oneline -5", "log"],
	["git diff HEAD", "diff"],
	["git stash list", "stash"],
	["git remote -v", "remote listing"],
	["echo committed to git", "word adjacent but no subcommand"],
	["git pushurl check", "no such subcommand word"],
	["npm run commit", "non-git tool"],
	["gitk push", "different binary"],
	["echo git", "lone git word"],
	["ls -la", "plain ls"],
];

let failures = 0;

for (const [command, label] of MUST_CATCH) {
	if (!isBlockedGitCommand(command)) {
		failures++;
		console.error(`FAIL (not caught): ${label}\n  ${command}`);
	}
}

for (const [command, label] of MUST_PASS) {
	if (isBlockedGitCommand(command)) {
		failures++;
		console.error(`FAIL (false positive): ${label}\n  ${command}`);
	}
}

// describeGitCommand summaries: [command, expected]
const SUMMARIES: Array<[string, string]> = [
	["git commit -m \"fix the nixfmt hook\"", "git commit: \u201cfix the nixfmt hook\u201d"],
	["cd /home/rutrum/dots && git add -A && git commit -m 'one liner'", "git commit: \u201cone liner\u201d"],
	["git commit --message=\"colon form\"", "git commit: \u201ccolon form\u201d"],
	["nix develop -c git commit -m \"wrapped msg\"", "git commit: \u201cwrapped msg\u201d"],
	["git -C /repo commit -m msg-after-flags", "git commit: \u201cmsg-after-flags\u201d"],
	["git push origin main", "git push origin main"],
	["git push --force origin feature branch-two", "git push origin feature branch-two"],
	["git push", "git push"],
	["git commit", "git commit"],
];

for (const [command, expected] of SUMMARIES) {
	const actual = describeGitCommand(command);
	if (actual !== expected) {
		failures++;
		console.error(`FAIL summary: ${command}\n  expected: ${expected}\n  actual:   ${actual}`);
	}
}

console.log(`${MUST_CATCH.length + MUST_PASS.length + SUMMARIES.length} tests, ${failures} failures`);
if (failures > 0) process.exit(1);
