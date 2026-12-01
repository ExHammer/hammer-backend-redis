defmodule Hammer.Redis.ScriptCacheTest do
  use ExUnit.Case, async: true

  @moduletag :redis

  defmodule FixWindow do
    @moduledoc false
    use Hammer, backend: Hammer.Redis, algorithm: :fix_window
  end

  defmodule SlidingWindow do
    @moduledoc false
    use Hammer, backend: Hammer.Redis, algorithm: :sliding_window
  end

  defmodule TokenBucket do
    @moduledoc false
    use Hammer, backend: Hammer.Redis, algorithm: :token_bucket
  end

  defmodule LeakyBucket do
    @moduledoc false
    use Hammer, backend: Hammer.Redis, algorithm: :leaky_bucket
  end

  # Every code path that runs a Lua script: {name, limiter, fun(key, n)}.
  # `n` varies the limit, so a script built from its arguments would show up
  # as more than one SHA.
  @script_calls [
    {"fix window hit_many/1", FixWindow,
     quote(do: fn key, n -> FixWindow.hit_many([{key, 60_000, 100 + n}]) end)},
    {"sliding window hit/3", SlidingWindow,
     quote(do: fn key, n -> SlidingWindow.hit(key, 60_000, 100 + n) end)},
    {"sliding window inc/3", SlidingWindow,
     quote(do: fn key, n -> SlidingWindow.inc(key, 60_000, 1 + n) end)},
    {"sliding window set/3", SlidingWindow,
     quote(do: fn key, n -> SlidingWindow.set(key, 60_000, 1 + n) end)},
    {"sliding window get/2", SlidingWindow,
     quote(do: fn key, _n -> SlidingWindow.get(key, 60_000) end)},
    {"token bucket hit/3", TokenBucket,
     quote(do: fn key, n -> TokenBucket.hit(key, 10, 100 + n) end)},
    {"token bucket hit_many/1", TokenBucket,
     quote(do: fn key, n -> TokenBucket.hit_many([{key, 10, 100 + n}]) end)},
    {"leaky bucket hit/3", LeakyBucket,
     quote(do: fn key, n -> LeakyBucket.hit(key, 10, 100 + n) end)},
    {"leaky bucket hit_many/1", LeakyBucket,
     quote(do: fn key, n -> LeakyBucket.hit_many([{key, 10, 100 + n}]) end)}
  ]

  setup do
    for limiter <- [FixWindow, SlidingWindow, TokenBucket, LeakyBucket] do
      start_supervised!({limiter, url: "redis://localhost:6379"})
    end

    handler = {__MODULE__, self()}
    :telemetry.attach(handler, [:redix, :pipeline, :stop], &__MODULE__.forward/4, self())
    on_exit(fn -> :telemetry.detach(handler) end)

    {:ok, %{key: "key#{:rand.uniform(1_000_000)}"}}
  end

  @doc false
  @spec forward([atom()], map(), map(), pid()) :: term()
  def forward(_event, _measurements, %{connection_name: name, commands: commands}, test) do
    send(test, {:redis_commands, name, commands})
  end

  # The script commands `limiter` sent while running `fun`, as {command, sha_or_script}
  defp script_commands(limiter, fun) do
    flush_mailbox()
    fun.()
    collect(limiter, [])
  end

  defp flush_mailbox do
    receive do
      {:redis_commands, _, _} -> flush_mailbox()
    after
      0 -> :ok
    end
  end

  defp collect(limiter, acc) do
    receive do
      {:redis_commands, ^limiter, commands} ->
        scripts =
          for [command, script | _] <- commands,
              command in ~w(EVAL EVALSHA),
              do: {command, script}

        collect(limiter, acc ++ scripts)

      {:redis_commands, _other, _commands} ->
        collect(limiter, acc)
    after
      0 -> acc
    end
  end

  for {name, limiter, fun} <- @script_calls do
    describe name do
      test "runs the cached script by SHA and never sends the body", %{key: key} do
        fun = unquote(fun)
        # make sure Redis holds the script, whatever ran before
        fun.(key, 0)

        assert [{"EVALSHA", sha}] = script_commands(unquote(limiter), fn -> fun.(key, 0) end)
        assert sha =~ ~r/\A[0-9a-f]{40}\z/
        assert [1] = Redix.command!(unquote(limiter), ["SCRIPT", "EXISTS", sha])
      end

      test "falls back to EVAL when Redis has lost the script", %{key: key} do
        fun = unquote(fun)
        expected = fun.("#{key}:a", 0)

        Redix.command!(unquote(limiter), ["SCRIPT", "FLUSH", "SYNC"])

        commands =
          script_commands(unquote(limiter), fn -> assert fun.("#{key}:b", 0) == expected end)

        # Another async test may have reloaded the script between the flush
        # and this call, in which case EVALSHA alone succeeds.
        assert [{"EVALSHA", sha} | fallback] = commands

        case fallback do
          [] -> :ok
          [{"EVAL", script}] -> assert sha == sha1(script)
        end

        # The fallback cached it again
        assert [{"EVALSHA", ^sha}] =
                 script_commands(unquote(limiter), fn -> fun.("#{key}:c", 0) end)
      end

      test "uses one script whatever the key and arguments", %{key: key} do
        fun = unquote(fun)

        shas =
          for n <- 1..20 do
            [{_command, sha} | _] =
              script_commands(unquote(limiter), fn -> fun.("#{key}:#{n}", n) end)

            sha
          end

        assert [_one_sha] = Enum.uniq(shas)
      end
    end
  end

  defp sha1(script), do: Base.encode16(:crypto.hash(:sha, script), case: :lower)
end
