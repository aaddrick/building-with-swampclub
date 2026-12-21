"""Helpers for the swamp-unifi verifiers: find a workflow's notify step and
evaluate its CEL gate on made-up drift results, so a verifier checks what the
gate does rather than how it's spelled.

The CEL here is the small subset these workflows use (&&, ||, !, ==, size(),
data.latest(model, instance).attributes.field, inputs.x), translated to Python.
"""
import re

import yaml


def load(path):
    return yaml.safe_load(open(path))


def notify_steps(wf):
    for job in wf.get("jobs", []) or []:
        for step in job.get("steps", []) or []:
            task = step.get("task", {}) or {}
            if task.get("modelIdOrName") == "apprise":
                yield job, step


def instances(text):
    return set(re.findall(r"data\.latest\(\s*['\"][\w-]+['\"]\s*,\s*['\"]([\w-]+)['\"]\s*\)", text or ""))


def evaluate(expr, inputs, attrs):
    """Evaluate a gate. attrs maps field -> value for every data.latest() read."""
    e = str(expr).strip()
    e = re.sub(r"^\$\{\{|\}\}$", "", e).strip()
    e = re.sub(r"data\.latest\(\s*['\"][\w-]+['\"]\s*,\s*['\"][\w-]+['\"]\s*\)\.attributes\.(\w+)", r"A['\1']", e)
    e = re.sub(r"inputs\.(\w+)", r"I['\1']", e)
    e = e.replace("&&", " and ").replace("||", " or ")
    e = re.sub(r"!(?!=)", " not ", e)
    e = re.sub(r"\btrue\b", "True", e)
    e = re.sub(r"\bfalse\b", "False", e)
    e = re.sub(r"\bsize\(", "len(", e)
    return bool(eval(e, {"__builtins__": {"len": len}}, {"A": attrs, "I": inputs}))


def check_guard(guard, extra_field, failures, where):
    """A guard skips when truthy. It must skip only when notification is off or
    the result is in sync with nothing extra (unmanaged/undeclared) found."""
    cases = [
        ({"notify": True}, {"inSync": True, extra_field: []}, True),
        ({"notify": True}, {"inSync": False, extra_field: []}, False),
        ({"notify": True}, {"inSync": True, extra_field: ["x"]}, False),
        ({"notify": False}, {"inSync": False, extra_field: ["x"]}, True),
    ]
    for inputs, attrs, skip in cases:
        try:
            got = evaluate(guard, inputs, attrs)
        except Exception as err:  # noqa: BLE001 - any failure to evaluate is a fail
            failures.append(f"{where}: could not evaluate guard ({err}): {guard!r}")
            return
        if got != skip:
            failures.append(f"{where}: guard gives skip={got} for notify={inputs['notify']}, "
                            f"inSync={attrs['inSync']}, {extra_field}={attrs[extra_field]} (want {skip})")
