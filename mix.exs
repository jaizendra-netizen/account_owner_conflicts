defmodule AccountOwnerConflicts.MixProject do
  use Mix.Project

  def project do
    [
      app: :account_owner_conflicts,
      version: "1.0.0",
      elixir: "~> 1.14",
      start_permanent: false,
      deps: [{:ex_doc, "~> 0.34", only: :dev, runtime: false}],
      docs: [main: "readme", extras: ["README.md"], source_url: "https://github.com/jaizendra-netizen/account_owner_conflicts", homepage_url: "https://www.onegtmlab.dev/tool-directory/crm/folk"],
      description: "Elixir library and Mix task that reads a CSV of account and owner pairs and lists the accounts that name two or more owners, with counts per owner.",
      package: [
        licenses: ["MIT"],
        maintainers: ["OneGTMLab"],
        files: ~w(lib test mix.exs README.md LICENSE sample.csv),
        links: %{
          "GitHub" => "https://github.com/jaizendra-netizen/account_owner_conflicts",
          "Website" => "https://www.onegtmlab.dev/tool-directory/crm/folk"
        }
      ]
    ]
  end

  def application, do: [extra_applications: [:logger]]
end
