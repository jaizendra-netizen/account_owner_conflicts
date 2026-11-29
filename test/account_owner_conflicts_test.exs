defmodule AccountOwnerConflictsTest do
  use ExUnit.Case

  import ExUnit.CaptureIO

  defp analyze!(csv) do
    {:ok, rows} = AccountOwnerConflicts.parse(csv)
    AccountOwnerConflicts.analyze(rows)
  end

  test "sample.csv numbers shown in the README (hand-checked)" do
    a = analyze!(File.read!("sample.csv"))
    # 13 data rows; "Gamma,owner b" and "alpha,Owner A" repeat an earlier pair
    assert a.rows == 13
    assert a.repeated == 2
    # Alpha Beta Gamma Delta Epsilon Zeta Eta
    assert a.accounts == 7
    assert a.owners == 3
    # Alpha, Gamma, Epsilon, Eta
    assert a.single == 4

    assert a.conflicts == [
             {"Beta", ["Owner A", "Owner B"]},
             {"Delta", ["Owner A", "Owner B", "Owner C"]},
             {"Zeta", ["Owner B", "Owner C"]}
           ]

    # A: Alpha Beta Delta Eta, shared Beta Delta. B: Beta Gamma Delta Zeta, shared Beta Delta Zeta.
    # C: Delta Epsilon Zeta, shared Delta Zeta. Sorted: B (3), A (2), C (2).
    assert a.per_owner == [{"Owner B", 4, 3}, {"Owner A", 4, 2}, {"Owner C", 3, 2}]

    out = AccountOwnerConflicts.render(a)
    # 3 of 7 = 42.857 percent
    assert out =~ "accounts with 2 or more owners (conflicts): 3 (42.9% of accounts)"
    assert out =~ "  Owner B: 4 accounts, 3 also owned by someone else"
    assert out =~ "  Delta: Owner A / Owner B / Owner C"
  end

  test "percentages are rounded half up to one decimal" do
    assert AccountOwnerConflicts.pct(3, 7) == "42.9%"
    assert AccountOwnerConflicts.pct(1, 8) == "12.5%"
    assert AccountOwnerConflicts.pct(1, 16) == "6.3%"
    assert AccountOwnerConflicts.pct(0, 5) == "0.0%"
  end

  test "labels are trimmed, case-insensitive, first spelling is shown" do
    a = analyze!("account,owner\n Acme ,Pat\nACME,PAT\nacme,Sam\n")
    assert a.accounts == 1
    assert a.repeated == 1
    assert a.conflicts == [{"Acme", ["Pat", "Sam"]}]
  end

  test "quoted fields with commas and doubled quotes" do
    a = analyze!("account,owner\n\"Alpha, Inc\",\"Say \"\"hi\"\"\"\n\"Alpha, Inc\",Bo\n")
    assert a.conflicts == [{"Alpha, Inc", ["Bo", "Say \"hi\""]}]
  end

  test "no conflict" do
    a = analyze!("account,owner\nA,x\nB,y\n")
    assert a.conflicts == []
    assert AccountOwnerConflicts.render(a) =~ "conflicts: none"
  end

  test "only the first 20 conflicts are listed" do
    rows = for i <- 10..40, o <- ["x", "y"], into: "account,owner\n", do: "acc#{i},#{o}\n"
    out = rows |> analyze!() |> AccountOwnerConflicts.render()
    assert out =~ "first 20 conflicts (of 31):"
    assert out =~ "acc29: x / y"
    refute out =~ "acc30:"
  end

  test "bad input gives clear errors" do
    assert {:error, "row 2: owner is empty"} = AccountOwnerConflicts.parse("account,owner\nA,x\nB, \n")
    assert {:error, "row 1: account is empty"} = AccountOwnerConflicts.parse("account,owner\n,x\n")
    assert {:error, "missing column(s): owner" <> _} = AccountOwnerConflicts.parse("account,team\nA,x\n")
    assert {:error, "no rows" <> _} = AccountOwnerConflicts.parse("account,owner\n")
    assert {:error, "empty input" <> _} = AccountOwnerConflicts.parse("")
    assert {:error, "row 1: expected 2 fields, found 3"} = AccountOwnerConflicts.parse("account,owner\na,b,c\n")
  end

  test "task: output and exit codes" do
    assert {:ok, 0, out} = Mix.Tasks.AccountOwnerConflicts.execute(["sample.csv"])
    assert out =~ "rows: 13"
    assert {:ok, 1, _} = Mix.Tasks.AccountOwnerConflicts.execute(["sample.csv", "--strict"])

    path = Path.join(System.tmp_dir!(), "aoc_clean_#{System.unique_integer([:positive])}.csv")
    File.write!(path, "account,owner\nA,x\nB,y\n")
    assert {:ok, 0, _} = Mix.Tasks.AccountOwnerConflicts.execute([path, "--strict"])
    File.rm!(path)
  end

  test "task: errors exit non-zero with a message" do
    assert {:error, "cannot read nope.csv: no such file or directory"} =
             Mix.Tasks.AccountOwnerConflicts.execute(["nope.csv"])

    assert {:error, "unknown option --bogus" <> _} = Mix.Tasks.AccountOwnerConflicts.execute(["sample.csv", "--bogus"])
    assert {:error, "usage:" <> _} = Mix.Tasks.AccountOwnerConflicts.execute([])

    err = capture_io(:stderr, fn -> assert catch_exit(Mix.Tasks.AccountOwnerConflicts.run(["nope.csv"])) == {:shutdown, 2} end)
    assert err =~ "error: cannot read nope.csv"

    capture_io(fn -> assert catch_exit(Mix.Tasks.AccountOwnerConflicts.run(["sample.csv", "--strict"])) == {:shutdown, 1} end)
  end
end
