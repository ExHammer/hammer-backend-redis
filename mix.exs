defmodule Hammer.Redis.MixProject do
  use Mix.Project

  @version "7.4.0"

  def project do
    [
      app: :hammer_backend_redis,
      description: "Redis backend for Hammer rate-limiter",
      source_url: "https://github.com/ExHammer/hammer-backend-redis",
      homepage_url: "https://github.com/ExHammer/hammer-backend-redis",
      version: @version,
      elixir: "~> 1.14",
      deps: deps(),
      aliases: aliases(),
      docs: docs(),
      package: package(),
      hex: hex(),
      test_coverage: [summary: [threshold: 85]]
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  def docs do
    [
      main: "readme",
      extras: ["README.md", "CHANGELOG.md"],
      skip_undefined_reference_warnings_on: ["README.md", "CHANGELOG.md"],
      source_ref: "v#{@version}"
    ]
  end

  def cli do
    [preferred_envs: [precommit: :test]]
  end

  # `mix precommit` runs the same checks as CI.
  defp aliases do
    [
      precommit: [
        "deps.unlock --check-unused",
        "compile --warnings-as-errors",
        "format --check-formatted",
        "credo --strict",
        "test --warnings-as-errors --cover --include redis --include slow"
      ]
    ]
  end

  defp deps do
    [
      {:benchee, "~> 1.2", only: :bench},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:mix_audit, "~> 2.1", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:ex_doc, "~> 0.34", only: :dev},
      {:hammer, "~> 7.0"},
      {:redix, "~> 1.5"}
    ]
  end

  # Supply-chain hardening: ignore Hex releases published less than 7 days ago
  # when resolving dependencies (requires Hex >= 2.6.0). Only affects this repo,
  # not downstream users. Urgent bypass: `HEX_COOLDOWN=0d mix deps.update <pkg>`.
  defp hex do
    [cooldown: "7d"]
  end

  defp package do
    [
      name: :hammer_backend_redis,
      maintainers: ["Emmanuel Pinault", "June Kelly"],
      licenses: ["MIT"],
      links: %{
        "GitHub" => "https://github.com/ExHammer/hammer-backend-redis",
        "Changelog" => "https://github.com/ExHammer/hammer-backend-redis/blob/master/CHANGELOG.md"
      }
    ]
  end
end
