defmodule Mix.Tasks.AccountOwnerConflicts do
  @shortdoc "List accounts that name two or more owners in a CSV"
  @moduledoc """
  Usage: `mix account_owner_conflicts accounts.csv [--strict]`

  CSV columns: account, owner. With `--strict` the task exits 1 when any conflict exists,
  otherwise 0. Exit code 2 means the input could not be read or the arguments are wrong.
  Background: https://www.onegtmlab.dev/tool-directory/crm/folk
  """
  use Mix.Task

  @usage "usage: mix account_owner_conflicts accounts.csv [--strict]"

  @impl true
  def run(args) do
    case execute(args) do
      {:ok, 0, output} ->
        Mix.shell().info(String.trim_trailing(output))

      {:ok, code, output} ->
        Mix.shell().info(String.trim_trailing(output))
        exit({:shutdown, code})

      {:error, message} ->
        Mix.shell().error("error: " <> message)
        exit({:shutdown, 2})
    end
  end

  @doc "Run the check. Returns `{:ok, exit_code, output}` or `{:error, message}`."
  @spec execute([String.t()]) :: {:ok, 0 | 1, String.t()} | {:error, String.t()}
  def execute(args) do
    case OptionParser.parse(args, strict: [strict: :boolean]) do
      {opts, [file], []} ->
        with {:ok, text} <- read(file),
             {:ok, rows} <- AccountOwnerConflicts.parse(text) do
          analysis = AccountOwnerConflicts.analyze(rows)
          conflict? = AccountOwnerConflicts.conflicts?(analysis)
          {:ok, if(opts[:strict] && conflict?, do: 1, else: 0), AccountOwnerConflicts.render(analysis)}
        end

      {_, _, [{flag, _} | _]} ->
        {:error, "unknown option #{flag}. #{@usage}"}

      _ ->
        {:error, @usage}
    end
  end

  defp read(file) do
    case File.read(file) do
      {:ok, text} -> {:ok, text}
      {:error, reason} -> {:error, "cannot read #{file}: #{:file.format_error(reason)}"}
    end
  end
end
