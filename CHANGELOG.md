# Changelog

## 7.4.0 - 2026-11-30

### Changed

- Lua scripts (sliding window, token bucket, leaky bucket and every `hit_many/1`) run with `EVALSHA` instead of `EVAL`, so the script body is no longer sent to Redis on every call. When Redis does not hold the script (first call, restart, failover, `SCRIPT FLUSH`) the call falls back to `EVAL`, which caches it again. Each script is a compile-time constant, so Redis caches one entry per algorithm regardless of keys or limits (#177)
- Bump `redix` to 1.10.0 and `hammer` to 7.5.1 (#170)

## 7.3.0 - 2026-09-30

### Added

- `hit_many/1` for the token bucket algorithm: checks several buckets in one atomic Redis round trip and consumes tokens only if every bucket allows, returning the longest wait on deny. On Redis Cluster the keys must share a hash tag (#164)
- `hit_many/1` for the leaky bucket and fixed window algorithms, with the same all-or-nothing behaviour. Unlike fixed window `hit/4`, a denied `hit_many/1` increments no counter

### Fixed

- Fixed window sets counter expiry with `PEXPIREAT` (milliseconds) instead of `EXPIREAT` (whole seconds). A window that doesn't end on a whole second, i.e. any `scale` that isn't a multiple of 1000ms, expired early or immediately, so its limit was not enforced (#165)
- Token bucket and leaky bucket deny waits count the time already elapsed towards the next token or leak, instead of overstating the wait by up to one full period (#165)
- Sliding window `inc/3`, `set/3` and `get/2` used a different Redis key than `hit/4`, so `get/2` never saw hits and `hit/4` ignored `inc/3` and `set/3`. All four now share `hit/4`'s key, so existing `hit/4` data carries over. Keys left by the old `inc/3`/`set/3` are no longer read and expire on their own (#166)
- Sliding window `inc/3` and `set/3` set a TTL of about two days instead of one window; it is now one window (#166)
- Sliding window works at millisecond precision. A `scale` under one second set `EXPIRE 0` and deleted the key, and the deny wait was rounded to whole seconds. Entries written by earlier versions (whole-second scores) are still counted (#166)
- Sliding window deny wait is the time until enough of the oldest requests leave the window, instead of the time until the whole key expires (up to one full window too long) (#166)
- Sliding window `get/2` and `inc/3` no longer count requests that have left the window (#166)
- Sliding window hits within the same microsecond were stored under the same member and counted once (#166)
- Sliding window no longer needs `EXPIRETIME` (#166)

### Changed

- Bump `redix` to 1.9.2 (#161)

## 7.2.1 - 2026-09-23

### Fixed

- Token bucket returns the real time until enough tokens have refilled on deny, instead of a flat `1000` (#160)
- Token bucket and leaky bucket refill/leak at millisecond resolution instead of whole seconds. A bucket with `refill_rate` greater than `capacity` is no longer capped at `capacity` requests per second, and sub-second retry waits are accurate (#160)
- Token bucket and leaky bucket carry the sub-token remainder across hits instead of discarding it on every allowed hit, which drained callers hitting faster than one token-period (#160)
- Leaky bucket deny wait is the time until the level drops below capacity; it was computed from `level - cost` and could be far too long or too short (#160)

### Changed

- Token bucket and leaky bucket store their clock in a new `last_update_ms` hash field. Buckets written by earlier versions (seconds in `last_update`) are converted on their next hit, so no reset happens on upgrade (#160)
- Bump `redix` to 1.9.1 (#158, #159)

## 7.2.0 - 2026-09-08

### Changed

- Document that Redis 7.0+ is required (`EXPIREAT ... NX` and `EXPIRETIME` were introduced in Redis 7.0) (#148)
- Bump `redix` to 1.8.2 and `hammer` to 7.5.0 (#151, #155)

### Fixed

- Raise `Redix.Error` on Redis command error replies instead of silently misinterpreting them as rate-limit results (#147)

## 7.1.1 - 2026-04-15

### Fixed

- Use Elixir timeout type in bucket specs

## 7.1.0 - 2025-08-05

### Added

- Implement sliding window algorithm with support for increment > 1
- Add inc/6 and set/6 functions for sliding window algorithm

## 7.0.2 - 2025-02-10

### Fixed

- Fix incorrect timeout typespec

## 7.0.1 - 2025-02-07

- Fix leaky bucket algorithm to use the correct formula on deny

## 7.0.0 - 2025-02-06

- Release candidate for 7.0.0. See [upgrade to v7](https://hexdocs.pm/hammer/upgrade-v7.html) for upgrade instructions.

## 7.0.0-rc.1 (2024-12-18)

### Changed

- Added `:algorithm` option to the backend with support for:
  - `:fix_window` (default) - Fixed time window rate limiting
  - `:leaky_bucket` - Constant rate limiting with burst capacity
  - `:token_bucket` - Token-based rate limiting with burst capacity
- Add benchmarks file and run them with `bench`

## 7.0.0-rc.0 (2024-12-06)

### Changed

- Conform to new Hammer API
- Remove Poolboy as it introduces unnecessary blocking.

## 6.2.0 (2024-12-04)

### Changed

- Package updates
- Add config to customize the redis prefix
- Deprecate Elixir 1.12 as this are no longer supported

## 6.1.2 (2022-11-11)

### Changed

- Applied credo suggestions
- Update dependencies

## 6.1.1 (2022-11-11)

### Changed

- package update and ownership transferred

## 6.1.0 (2019-09-03)

### Changed

- Return actual count upon bucket creation (thanks to @davelively14, https://github.com/ExHammer/hammer-backend-redis/pull/16)


## 6.0.1 (2019-07-13)

### Added

- Accept an optional `redis_url` option

### Changed

- Updated dependencies in test environment (thanks to @ono, https://github.com/ExHammer/hammer-backend-redis/pull/14)

### Fixed

- Fixed a crash in `delete_buckets` (thanks to @ono, https://github.com/ExHammer/hammer-backend-redis/pull/15)


## 6.0.0 (2018-10-13)

### Changed

- Raise an error if `expiry_ms` is not configured explicitly
- Update the `redix` dependency to `~> 0.8`


### Fixed

- Actually honor `:redis_config`, as is claimed in the documentation

## 5.0.0 (2018-10-13)

### Changed

- Update to the new custom-increment api

## 4.0.3 (2018-05-08)

### Fixed

- Fix a rare crash, again related to race-conditions
  (https://github.com/ExHammer/hammer-backend-redis/issues/11#issuecomment-387202359)

## 4.0.2 (2018-04-27)

### Fixed

- Fixed race-condition, really this time
  (https://github.com/ExHammer/hammer-backend-redis/issues/11)


## 4.0.1 (2018-04-24)

### Fixed

- Fixed a race-condition that could cause crashes
  (https://github.com/ExHammer/hammer-backend-redis/issues/11)


## 4.0.0 (2018-04-23)

### Changed

- Update to `Hammer 4.0`


## 3.0.0 (2018-02-20)

### Changed

- Require elixir >= 1.6


## 2.0.0 (2017-09-24)

### Changed

- Updated to new Hammer API


## 1.0.0 (2017-08-27)

### Changed

- `hammer_backend_redis` now explicitly depends on `hammer`
- Implement the `Hammer.Backend` behaviour
- Alias `redix_config` to `redis_config` in the config list, for convenience


## 0.1.0 (2017-07-31)

Initial release.
