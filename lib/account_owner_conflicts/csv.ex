defmodule AccountOwnerConflicts.Csv do
  @moduledoc false
  # Small CSV reader: comma separated, double-quoted fields may hold commas, line breaks and
  # `""` for a quote. Blank lines are skipped. Returns a list of records (lists of strings).

  @spec records(String.t()) :: {:ok, [[String.t()]]} | {:error, String.t()}
  def records(text) do
    text |> String.replace_prefix("﻿", "") |> scan([], [], "", false)
  end

  defp scan(<<"\"\"", rest::binary>>, rows, fields, cur, true), do: scan(rest, rows, fields, cur <> "\"", true)
  defp scan(<<"\"", rest::binary>>, rows, fields, cur, true), do: scan(rest, rows, fields, cur, false)
  defp scan(<<"\"", rest::binary>>, rows, fields, "", false), do: scan(rest, rows, fields, "", true)
  defp scan(<<",", rest::binary>>, rows, fields, cur, false), do: scan(rest, rows, [cur | fields], "", false)
  defp scan(<<"\r\n", rest::binary>>, rows, fields, cur, false), do: scan(rest, finish(rows, fields, cur), [], "", false)
  defp scan(<<"\n", rest::binary>>, rows, fields, cur, false), do: scan(rest, finish(rows, fields, cur), [], "", false)
  defp scan(<<"\r", rest::binary>>, rows, fields, cur, false), do: scan(rest, finish(rows, fields, cur), [], "", false)
  defp scan(<<c, rest::binary>>, rows, fields, cur, q), do: scan(rest, rows, fields, <<cur::binary, c>>, q)
  defp scan(<<>>, _rows, _fields, _cur, true), do: {:error, "a quoted field is not closed"}
  defp scan(<<>>, rows, fields, cur, false), do: {:ok, Enum.reverse(finish(rows, fields, cur))}

  # A line with a single empty field is a blank line and is skipped.
  defp finish(rows, [], ""), do: rows
  defp finish(rows, fields, cur), do: [Enum.reverse([cur | fields]) | rows]
end
