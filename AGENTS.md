# AGENTS.md

Guide for AI assistants and humans working in this repo.

## What this is

**Hearth Auth**: the sign-in, sign-up, first-run setup, invitation and
account security code for Hearth apps (Wishlists, Wherewithal, and
Whereabouts once it moves over), as a Rails engine. Apps install it from
GitHub, pinned to a tag. [README.md](README.md) covers what it does and how
apps install it; [CHANGELOG.md](CHANGELOG.md) covers what each version
changed.

## Working here

```sh
bundle install
bundle exec rake test   # the gem's tests, against the dummy app in test/dummy
bundle exec rubocop
```

- The primary branch is `master`.
- Change sign-in here, not in the apps: an app only keeps its hooks
  (subclasses of the setup and invitation controllers), its partial
  overrides in `app/views/hearth_auth/`, its initializer and its locale file.
- Public forms never email an address without an account. Only things a
  signed-in person asks for (invitations, email-change confirmations) go to
  new addresses.
- Two-step verification must never be skippable: nothing signs anyone in
  before the code check.

## Releasing a version

**Every version gets a CHANGELOG entry, a tag and a GitHub release.** A tag
alone isn't a release: the release is where people see what changed.

1. Add the version's entry to the top of `CHANGELOG.md`, dated, with what
   changed, anything **Breaking** (what an app must change), and any
   **Database change** (the migration to add).
2. Bump `lib/hearth_auth/version.rb` and `package.json`, and the
   `hearth_auth (x.y.z)` lines in `Gemfile.lock` (only those lines).
3. Run the tests and RuboCop, and commit.
4. Tag it on `master`: `git tag -a vX.Y.Z -m "Hearth Auth X.Y.Z: <summary>"`,
   then push `master` and the tag.
5. Make the GitHub release from that tag, its notes being the version's
   CHANGELOG entry:
   ```sh
   gh release create vX.Y.Z --verify-tag --title "Hearth Auth X.Y.Z" --notes-file notes.md --latest
   ```
   If a version shipped inside a later one (0.2.0 inside 0.3.0), put its
   entry in the later release's notes too.
6. Check `gh release list` shows it as Latest.

Ask before each outward step (pushing, tagging, releasing) unless the
request already says to. Releasing the gem doesn't include updating the
apps: moving Wishlists or Wherewithal to the new tag, merging their
branches or pushing them is a separate request.
