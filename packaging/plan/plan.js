import { execFileSync } from "node:child_process";
import { appendFileSync, writeFileSync } from "node:fs";
import { analyzeCommits } from "@semantic-release/commit-analyzer";
import { generateNotes } from "@semantic-release/release-notes-generator";

const { GITHUB_OUTPUT, GITHUB_REPOSITORY, NOTES } = process.env;
const preset = "conventionalcommits";
const git = (...args) => execFileSync("git", args, { encoding: "utf8", maxBuffer: 1 << 28 }).trim();

const gitTag = git("describe", "--tags", "--abbrev=0", "--match", "v[0-9]*.[0-9]*.[0-9]*", "HEAD");
const last = /^v(\d+)\.(\d+)\.(\d+)$/.exec(gitTag)?.slice(1).map(Number);
if (!last) throw new Error(`${gitTag} is no release`);
const gitHead = git("rev-parse", "HEAD");
const commits = git("log", "-z", "--format=%H%x1f%cI%x1f%B", `${gitTag}..HEAD`)
  .split("\0")
  .filter(Boolean)
  .map((entry) => entry.split("\x1f"))
  .map(([hash, date, message]) => ({ hash, committerDate: new Date(date), message: message.trim() }));

const context = {
  commits,
  cwd: import.meta.dirname,
  lastRelease: { gitTag, version: last.join(".") },
  logger: console,
  options: { repositoryUrl: `https://github.com/${GITHUB_REPOSITORY}` },
};
const type = await analyzeCommits({ preset, releaseRules: [{ breaking: true, release: "minor" }] }, context);
if (type) {
  const [major, minor, patch] = last;
  const version = { major: [major + 1, 0, 0], minor: [major, minor + 1, 0], patch: [major, minor, patch + 1] }[type].join(".");
  const nextRelease = { type, version, gitHead, gitTag: `v${version}` };
  writeFileSync(NOTES, await generateNotes({ preset }, { ...context, nextRelease }));
  appendFileSync(GITHUB_OUTPUT, `version=${version}\n`);
}
