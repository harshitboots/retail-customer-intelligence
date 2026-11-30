"""Structural checks on the Databricks Asset Bundle config (no workspace needed)."""

from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]


def _load(path: Path) -> dict:
    return yaml.safe_load(path.read_text())


def test_bundle_has_dev_target_in_development_mode():
    bundle = _load(ROOT / "databricks.yml")
    dev = bundle["targets"]["dev"]
    assert dev["mode"] == "development"
    assert dev["default"] is True
    assert dev["variables"]["catalog"] == "retail_ml_dev"


def test_every_job_is_tagged_with_project_and_env():
    for path in (ROOT / "resources").glob("*.yml"):
        jobs = (_load(path).get("resources") or {}).get("jobs") or {}
        for key, job in jobs.items():
            tags = job.get("tags", {})
            assert tags.get("project") == "retail-customer-intelligence", f"{path.name}:{key}"
            assert "env" in tags, f"{path.name}:{key}"


def test_job_python_files_exist():
    for path in (ROOT / "resources").glob("*.yml"):
        jobs = (_load(path).get("resources") or {}).get("jobs") or {}
        for job in jobs.values():
            for task in job.get("tasks", []):
                py = task.get("spark_python_task", {}).get("python_file")
                if py:
                    assert (path.parent / py).resolve().exists(), py


def test_staging_and_prod_are_production_mode_and_run_as_service_principals():
    targets = _load(ROOT / "databricks.yml")["targets"]
    for name, catalog in [("staging", "retail_ml_staging"), ("prod", "retail_ml_prod")]:
        target = targets[name]
        assert target["mode"] == "production", name
        assert target["run_as"]["service_principal_name"], name
        assert target["variables"]["catalog"] == catalog, name
        assert target["workspace"]["root_path"].startswith("/Workspace/Shared/"), name


def test_each_target_points_at_its_own_workspace():
    targets = _load(ROOT / "databricks.yml")["targets"]
    hosts = {t["workspace"]["host"] for t in targets.values()}
    assert len(hosts) == 3
