"""Static regression tests for Phase 03 (DEF-004): single source of truth & no fabricated formulas."""

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
REF = ROOT / "lib" / "core" / "data" / "baby_development_reference.dart"
CALC = ROOT / "lib" / "core" / "data" / "pregnancy_calculations.dart"
MOM = ROOT / "lib" / "features" / "mom" / "baby" / "baby_development_data.dart"
DAD = ROOT / "lib" / "features" / "dad" / "baby" / "dad_baby_data.dart"


def test_def_004_single_source_of_truth_wiring():
    assert REF.exists()
    calc_src = CALC.read_text(encoding="utf-8")
    mom_src = MOM.read_text(encoding="utf-8")
    dad_src = DAD.read_text(encoding="utf-8")

    assert "BabyDevelopmentReference.dashboardSizeComparison" in calc_src
    assert "BabyDevelopmentReference.sizeComparisonForWeek" in mom_src
    assert "BabyDevelopmentReference.sizeComparisonForWeek" in dad_src
    assert "BabyDevelopmentReference.milestoneForWeek" in mom_src
    assert "BabyDevelopmentReference.unavailableLabel" in mom_src


def test_def_004_no_divergent_snapshots_or_fallback_math():
    mom_src = MOM.read_text(encoding="utf-8")
    assert "_weekSnapshots" not in mom_src
    assert "_fallbackLength" not in mom_src
    assert "_fallbackWeight" not in mom_src
    assert "_fallbackSize" not in mom_src
    for forbidden in ("'Plum'", "'Avocado'", "'Banana'", "'Eggplant'", "'Squash'", "'Romaine'"):
        assert forbidden not in mom_src


def test_def_004_measurement_methods_separated_and_monotonic():
    src = REF.read_text(encoding="utf-8")
    entries = re.findall(
        r"(\d+):\s*FetalMilestoneMeasurement\(\s*week:\s*\1,\s*lengthCm:\s*([0-9.]+),\s*"
        r"lengthMethod:\s*FetalLengthMethod\.(\w+),\s*weightGrams:\s*(\d+),",
        src,
    )
    assert len(entries) == 8
    crl = []
    chl = []
    weights = []
    for week, length_cm, method, weight_g in entries:
        w, l, wg = int(week), float(length_cm), int(weight_g)
        weights.append((w, wg))
        if method == "crownRumpLength":
            crl.append((w, l))
        else:
            assert method == "crownHeelLength"
            chl.append((w, l))

    assert [x[1] for x in crl] == sorted(x[1] for x in crl)
    assert len({x[1] for x in crl}) == len(crl)
    assert [x[1] for x in chl] == sorted(x[1] for x in chl)
    assert len({x[1] for x in chl}) == len(chl)
    assert [x[1] for x in weights] == sorted(x[1] for x in weights)
    assert len({x[1] for x in weights}) == len(weights)
    # Non-overlapping week split: CRL <= 16, CHL >= 20
    assert max(x[0] for x in crl) <= 19
    assert min(x[0] for x in chl) >= 20
