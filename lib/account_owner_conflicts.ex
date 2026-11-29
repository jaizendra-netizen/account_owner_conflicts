defmodule AccountOwnerConflicts do
  @moduledoc """
  List the accounts that name two or more owners in a CSV you supply.

  Input columns: `account` and `owner` (labels). Labels are trimmed and compared
  case-insensitively; the first spelling seen is the one shown. The same account and owner
  pair on two rows counts once, and the number of such repeated rows is reported. Extra
  columns are ignored.

  The library lists where your own file names two owners. It cannot tell which owner is right.
  """

  alias AccountOwnerConflicts.Csv

  @required ["account", "owner"]
  @max_conflicts 20

  @type row :: %{row: pos_integer(), account: String.t(), owner: String.t()}

  @doc "Parse CSV text into rows. Errors name the row (data rows are counted from 1, header excluded)."
  @spec parse(String.t()) :: {:ok, [row]} | {:error, String.t()}
  def parse(text) do
    with {:ok, records} <- Csv.records(text) do
      case records do
        [] -> {:error, "empty input: no header row"}
        [header | data] -> build(header, data)
      end
    end
  end

  defp build(header, data) do
    cols = Enum.map(header, &(&1 |> String.trim() |> String.downcase()))
    missing = Enum.reject(@required, &(&1 in cols))

    if missing != [] do
      {:error, "missing column(s): #{Enum.join(missing, ", ")} (columns needed: #{Enum.join(@required, ", ")})"}
    else
      ia = Enum.find_index(cols, &(&1 == "account"))
      io = Enum.find_index(cols, &(&1 == "owner"))

      result =
        data
        |> Enum.with_index(1)
        |> Enum.reduce_while({:ok, []}, fn {fields, n}, {:ok, acc} ->
          account = fields |> Enum.at(ia, "") |> String.trim()
          owner = fields |> Enum.at(io, "") |> String.trim()

          cond do
            length(fields) != length(cols) ->
              {:halt, {:error, "row #{n}: expected #{length(cols)} fields, found #{length(fields)}"}}

            account == "" ->
              {:halt, {:error, "row #{n}: account is empty"}}

            owner == "" ->
              {:halt, {:error, "row #{n}: owner is empty"}}

            true ->
              {:cont, {:ok, [%{row: n, account: account, owner: owner} | acc]}}
          end
        end)

      case result do
        {:ok, []} -> {:error, "no rows: the file has a header and no data"}
        {:ok, acc} -> {:ok, Enum.reverse(acc)}
        {:error, _} = err -> err
      end
    end
  end

  @doc """
  Analyse the rows. Returns a map with `:rows`, `:repeated`, `:accounts`, `:owners`,
  `:single`, `:conflicts` (list of `{account, [owner]}`, accounts and owners sorted
  case-insensitively) and `:per_owner` (list of `{owner, accounts, shared}`).
  """
  @spec analyze([row]) :: map()
  def analyze(rows) do
    st =
      Enum.reduce(rows, %{accounts: %{}, anames: %{}, onames: %{}, repeated: 0}, fn r, st ->
        ak = key(r.account)
        ok = key(r.owner)
        owners = Map.get(st.accounts, ak, MapSet.new())

        %{
          st
          | accounts: Map.put(st.accounts, ak, MapSet.put(owners, ok)),
            anames: Map.put_new(st.anames, ak, r.account),
            onames: Map.put_new(st.onames, ok, r.owner),
            repeated: st.repeated + if(MapSet.member?(owners, ok), do: 1, else: 0)
        }
      end)

    conflict_keys =
      st.accounts |> Enum.filter(fn {_, o} -> MapSet.size(o) >= 2 end) |> Enum.map(&elem(&1, 0)) |> Enum.sort()

    conflicts =
      Enum.map(conflict_keys, fn ak ->
        owners = st.accounts[ak] |> Enum.sort() |> Enum.map(&st.onames[&1])
        {st.anames[ak], owners}
      end)

    per_owner =
      st.onames
      |> Enum.map(fn {ok, name} ->
        owned = for {_ak, os} <- st.accounts, MapSet.member?(os, ok), do: MapSet.size(os)
        {name, ok, length(owned), Enum.count(owned, &(&1 >= 2))}
      end)
      |> Enum.sort_by(fn {_name, ok, _n, shared} -> {-shared, ok} end)
      |> Enum.map(fn {name, _ok, n, shared} -> {name, n, shared} end)

    %{
      rows: length(rows),
      repeated: st.repeated,
      accounts: map_size(st.accounts),
      owners: map_size(st.onames),
      single: map_size(st.accounts) - length(conflict_keys),
      conflicts: conflicts,
      per_owner: per_owner
    }
  end

  @doc "True when at least one account names two or more owners."
  @spec conflicts?(map()) :: boolean()
  def conflicts?(%{conflicts: c}), do: c != []

  @doc "Render the analysis as text."
  @spec render(map()) :: String.t()
  def render(a) do
    head = [
      "rows: #{a.rows}",
      "repeated rows (same account and owner as an earlier row): #{a.repeated}",
      "accounts: #{a.accounts}",
      "owners: #{a.owners}",
      "accounts with exactly one owner: #{a.single}",
      "accounts with 2 or more owners (conflicts): #{length(a.conflicts)} (#{pct(length(a.conflicts), a.accounts)} of accounts)",
      "per owner (conflicting accounts desc, then owner):"
    ]

    owners = Enum.map(a.per_owner, fn {o, n, s} -> "  #{o}: #{n} accounts, #{s} also owned by someone else" end)

    shown = Enum.take(a.conflicts, @max_conflicts)

    tail =
      if shown == [] do
        ["conflicts: none"]
      else
        title =
          if length(a.conflicts) > @max_conflicts,
            do: "first #{@max_conflicts} conflicts (of #{length(a.conflicts)}):",
            else: "conflicts:"

        [title | Enum.map(shown, fn {acc, os} -> "  #{acc}: #{Enum.join(os, " / ")}" end)]
      end

    Enum.join(head ++ owners ++ tail, "\n") <> "\n"
  end

  @doc "Percentage with one decimal, rounded half up, as text such as `42.9%`."
  @spec pct(non_neg_integer(), non_neg_integer()) :: String.t()
  def pct(_n, 0), do: "0.0%"

  def pct(n, total) do
    t = div(n * 2000 + total, 2 * total)
    "#{div(t, 10)}.#{rem(t, 10)}%"
  end

  defp key(label), do: label |> String.trim() |> String.downcase()
end
