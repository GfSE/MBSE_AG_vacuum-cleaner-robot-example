#!/usr/bin/env python3
"""Check a SysML v2 model against the model rules written in the model itself.

The rules are metadata usages of ``model_rules::Rule`` (see
``library/ModelRules.sysml``). This script parses the model together with the
rule files using OpenSysML, reads the rules from the model, runs one check per
rule kind, honours ``model_rules::Waiver`` annotations and reports findings on
the console, as GitHub annotations and as a Markdown summary.

Usage:
    python check_model_rules.py MODEL_PATH... --rules RULES_PATH...
        [--exclude GLOB]... [--format text|github] [--summary FILE]
        [--json FILE] [--fail-on error|warning|info|never]
        [--annotate-only LIST_FILE]

MODEL_PATH and RULES_PATH are .sysml files or folders (searched recursively).
Rule files are parsed with the model but not checked themselves.
"""

import argparse
import fnmatch
import json
import os
import re
import sys
from collections import Counter, defaultdict
from dataclasses import dataclass, field
from pathlib import Path

SEVERITY_ORDER = {"info": 0, "warning": 1, "error": 2}
RULE_TYPE = "model_rules::Rule"
WAIVER_TYPE = "model_rules::Waiver"

# Element groups a rule's appliesTo may name besides concrete metaclass names.
GROUP_PACKAGE = "Package"
GROUP_DEFINITION = "Definition"
GROUP_USAGE = "Usage"

# Generated or relationship-like elements that carry no name of their own and
# are never subject to naming, documentation or dead-code rules.
SKIPPED_TYPES = {
    "ConjugatedPortDefinition", "MetadataUsage", "Documentation", "Comment",
    "SatisfyRequirementUsage", "BindingConnectorAsUsage", "SuccessionAsUsage",
    "TransitionUsage",
}

# Keywords that may precede a declaration and say nothing about its name.
MODIFIERS = {
    "public", "private", "protected", "abstract", "variation", "variant",
    "individual", "readonly", "derived", "end", "in", "out", "inout",
    "snapshot", "timeslice", "constant", "composite", "portion", "ordered",
    "nonunique", "standard", "library", "parallel", "ref",
}
# Keywords that start a usage; the declared name follows them.
USAGE_KEYWORDS = {
    "part", "port", "attribute", "item", "action", "state", "interface",
    "connection", "requirement", "constraint", "calc", "enum", "occurrence",
    "flow", "allocation", "view", "viewpoint", "rendering", "concern",
    "verification", "analysis", "use", "case", "metadata", "message",
    "event", "exhibit", "perform", "include", "subject", "actor",
    "stakeholder", "objective", "objective", "feature",
}


# ---------------------------------------------------------------------------
# Source locations
# ---------------------------------------------------------------------------

def _blank(match):
    """Replace a comment or string by spaces, keeping its line breaks."""
    return re.sub(r"[^\n]", " ", match.group(0))


def strip_comments(text):
    """Blank out comments and string contents, keeping positions and names."""
    text = re.sub(r"/\*.*?\*/", _blank, text, flags=re.S)
    text = re.sub(r"//[^\n]*", _blank, text)
    text = re.sub(r'"(?:[^"\\\n]|\\.)*"', lambda m: '"' + " " * (len(m.group(0)) - 2) + '"', text)
    return text


TOKEN = re.compile(r"'[^'\n]*'|[A-Za-z_][A-Za-z0-9_]*|:>>|::>|:>|::|\S")


def _unquote(name):
    return name[1:-1] if name.startswith("'") and name.endswith("'") else name


def _is_name(token):
    return bool(re.match(r"^('[^']*'|[A-Za-z_][A-Za-z0-9_]*)$", token))


def declared_name(header):
    """The name a declaration header declares, or None when it declares none."""
    tokens = TOKEN.findall(header)
    # Drop short names such as 'package <VRSA> VRS_Actors': they are not the name.
    cleaned, skip = [], False
    for t in tokens:
        if t == "<" and not skip:
            skip = True
        elif t == ">" and skip:
            skip = False
        elif not skip:
            cleaned.append(t)
    tokens = cleaned if not skip else tokens
    while tokens and (tokens[0] in MODIFIERS or tokens[0] in "#@"):
        if tokens[0] in "#@" and len(tokens) > 1:
            tokens = tokens[2:]
        else:
            tokens = tokens[1:]
    if not tokens:
        return None
    if tokens[0] == "package":
        return _unquote(tokens[1]) if len(tokens) > 1 and _is_name(tokens[1]) else None
    if "def" in tokens[:4]:
        i = tokens.index("def")
        return _unquote(tokens[i + 1]) if i + 1 < len(tokens) and _is_name(tokens[i + 1]) else None
    if tokens[0] in USAGE_KEYWORDS:
        rest = tokens[1:]
        while rest and rest[0] in USAGE_KEYWORDS | MODIFIERS:
            rest = rest[1:]
        if rest and rest[0] == ":>>" and len(rest) > 1 and _is_name(rest[1]):
            return _unquote(rest[1])
        if rest and _is_name(rest[0]):
            return _unquote(rest[0])
        return None
    if tokens[0] == ":>>" and len(tokens) > 1 and _is_name(tokens[1]):
        return _unquote(tokens[1])
    if _is_name(tokens[0]) and (len(tokens) == 1 or tokens[1] in (":", ":>", ":>>", "=", "[")):
        return _unquote(tokens[0])
    return None


def import_target(header):
    """The imported name of an import header, or None for other headers."""
    m = re.match(r"\s*(?:(public|private|protected)\s+)?import\s+(?:all\s+)?(\S+)", header)
    return (m.group(1), m.group(2).rstrip(";")) if m else None


@dataclass
class Located:
    path: str
    line: int


class SourceIndex:
    """Finds the file and line where a qualified name is declared."""

    def __init__(self, files):
        self.decl = {}                         # qualified name -> Located
        self.by_file = defaultdict(list)       # path -> [(line, qualified name)] in source order
        self.imports = defaultdict(list)       # owner qualified name -> [(target, Located)]
        self.texts = {}
        for path in files:
            text = Path(path).read_text(encoding="utf-8", errors="replace")
            self.texts[path] = strip_comments(text)
            self._index(path, self.texts[path])

    def _index(self, path, text):
        stack = []
        start = 0
        for i, ch in enumerate(text):
            if ch not in "{};":
                continue
            header = text[start:i]
            if ch in "{;":
                stripped = header.lstrip()
                line = text.count("\n", 0, start + (len(header) - len(stripped))) + 1
                here = Located(path, line)
                imp = import_target(header)
                name = None if imp else declared_name(header)
                if imp:
                    self.imports["::".join(n for n in stack if n)].append((imp, here))
                elif name is not None and None not in stack:
                    qualified = "::".join(stack + [name])
                    self.decl.setdefault(qualified, here)
                    self.by_file[path].append((line, qualified))
                if ch == "{":
                    stack.append(name)
            else:
                if stack:
                    stack.pop()
            start = i + 1

    def locate(self, qualified_name, owners):
        """Where an element is declared, walking up its owners when needed."""
        name = qualified_name
        seen = set()
        while name and name not in seen:
            seen.add(name)
            if name in self.decl:
                return self.decl[name]
            name = owners.get(name)
        return None

    def element_at(self, path, line):
        """The innermost element declared at or before a line of a file."""
        best = None
        for decl_line, qualified in self.by_file.get(path, []):
            if decl_line <= line:
                best = qualified
            else:
                break
        return best or ""

    def mentions(self, name):
        """How often a name occurs as a whole word outside comments, in all files."""
        pattern = re.compile(r"(?<![A-Za-z0-9_'])" + re.escape(name) + r"(?![A-Za-z0-9_'])")
        return sum(len(pattern.findall(t)) for t in self.texts.values())


# ---------------------------------------------------------------------------
# Rules, waivers and findings
# ---------------------------------------------------------------------------

@dataclass
class Rule:
    id: str
    name: str
    kind: str
    severity: str
    text: str
    applies_to: list = field(default_factory=list)
    pattern: str = None
    trigger: str = None
    source: str = None


@dataclass
class Finding:
    rule: Rule
    severity: str
    message: str
    element: str
    location: Located = None
    waived_by: str = None


def _enum_name(value):
    name = getattr(value, "name", None) or str(value)
    return name.split("::")[-1]


def read_rules(model, elements):
    rules = []
    for e in elements.values():
        if e.type != "MetadataUsage" or e.get("type") != RULE_TYPE or not e.get("declaredName"):
            continue
        attrs = {a.name: a.value for a in model.get(e.id).attribute_facts()}
        applies = attrs.get("appliesTo") or ""
        rules.append(Rule(
            id=e.id,
            name=e.get("declaredName"),
            kind=_enum_name(model.eval(e.id + "::kind")),
            severity=_enum_name(model.eval(e.id + "::severity")),
            text=attrs.get("text") or "{name}",
            applies_to=[a.strip() for a in applies.split(",") if a.strip()],
            pattern=attrs.get("pattern"),
            trigger=attrs.get("trigger"),
            source=attrs.get("source"),
        ))
    return rules


def read_waivers(model, elements):
    """(rule name, annotated element id, reason, waiver id) for every waiver."""
    waivers = []
    for e in elements.values():
        if e.type == "MetadataUsage" and e.get("type") == WAIVER_TYPE:
            attrs = {a.name: a.value for a in model.get(e.id).attribute_facts()}
            waivers.append(((attrs.get("rule") or "").split("::")[-1], e.get("owner"),
                            (attrs.get("reason") or "").strip(), e.id))
    return waivers


def applies(rule, element):
    t = element.type
    if t in SKIPPED_TYPES:
        return False
    for a in rule.applies_to:
        if a == t:
            return True
        if a == GROUP_DEFINITION and t.endswith("Definition"):
            return True
        if a == GROUP_USAGE and t.endswith("Usage"):
            return True
    return False


def fill(rule, **values):
    values.setdefault("pattern", rule.pattern or "")
    text = rule.text
    for key, value in values.items():
        text = text.replace("{" + key + "}", str(value))
    return text


class Checker:
    def __init__(self, model, elements, index, rule_files, diagnostics):
        self.model = model
        self.elements = elements
        self.index = index
        self.rule_files = rule_files
        self.diagnostics = diagnostics
        self.owners = {k: e.get("owner") for k, e in elements.items()}
        self.findings = []

    def where(self, element_id):
        return self.index.locate(element_id, self.owners)

    def in_scope(self, element_id):
        loc = self.where(element_id)
        return not (loc and loc.path in self.rule_files)

    def candidates(self, rule):
        for e in self.elements.values():
            if applies(rule, e) and self.in_scope(e.id):
                yield e

    def add(self, rule, element_id, message, location=None):
        self.findings.append(Finding(rule, rule.severity, message, element_id,
                                     location or self.where(element_id)))

    # One method per rule kind -------------------------------------------------

    def check_languageConformance(self, rule):
        for d in self.diagnostics:
            # A parser error takes the rule's severity; a parser warning stays a
            # warning at most.
            sev = rule.severity
            if d.severity != "error":
                sev = min("warning", rule.severity, key=SEVERITY_ORDER.get)
            element = self.index.element_at(d.file, d.start_line)
            self.findings.append(Finding(rule, sev, fill(rule, message=d.message, name=d.message),
                                         element, Located(d.file, d.start_line)))

    def check_namingConvention(self, rule):
        regex = re.compile(rule.pattern or ".*")
        for e in self.candidates(rule):
            name = e.get("declaredName")
            if name and not regex.search(name):
                self.add(rule, e.id, fill(rule, name=name))

    def check_requiredDocumentation(self, rule):
        has_comment = {e.get("owner") for e in self.elements.values() if e.type == "Comment"}
        for e in self.candidates(rule):
            if e.get("declaredName") and not (e.get("documentation") or "").strip():
                msg = fill(rule, name=e.get("declaredName"))
                if e.id in has_comment:
                    msg += " (it has a plain comment: use doc /* ... */)"
                self.add(rule, e.id, msg)

    def check_importVisibility(self, rule):
        # Imports are not elements a query lists, so they are read from the
        # ownedImport of every namespace that can hold them.
        regex = re.compile(rule.pattern or "^private$")
        try:
            self._imports_from_model(rule, regex)
        except Exception as error:      # e.g. a model the service cannot convert
            print(f"note: imports read from the source text ({type(error).__name__})", file=sys.stderr)
            for owner, imports in self.index.imports.items():
                if not self.in_scope(owner):
                    continue
                for (visibility, written), located in imports:
                    if located.path not in self.rule_files and not regex.search(visibility or ""):
                        self.add(rule, owner, fill(rule, name=written.rstrip(":*")), located)

    def _imports_from_model(self, rule, regex):
        found = []
        for owner in self.elements.values():
            if not (owner.type == "Package" or owner.type.endswith("Definition")):
                continue
            if owner.type in SKIPPED_TYPES or not self.in_scope(owner.id):
                continue
            imports = [v for p in self.model.element_properties(None, "ownedImport", name=owner.id)
                       for v in p.values]
            for imp in imports:
                props = {p.name: [str(v) for v in p.values]
                         for p in self.model.element_properties(
                             None, "visibility", "importedNamespace", "importedMembership", id=imp.id)}
                visibility = (props.get("visibility") or [""])[0]
                target = (props.get("importedNamespace") or props.get("importedMembership") or ["?"])[0]
                if regex.search(visibility):
                    continue
                loc = None
                for (_, written), located in self.index.imports.get(owner.id, []):
                    if written.rstrip(":*").startswith(target) or target.startswith(written.rstrip(":*")):
                        loc = located
                        break
                found.append((owner.id, target, loc or self.where(owner.id)))
        for owner_id, target, loc in found:   # all read before any is reported
            self.add(rule, owner_id, fill(rule, name=target), loc)

    def check_uniqueDefinitionName(self, rule):
        by_name = defaultdict(list)
        for e in self.candidates(rule):
            if e.get("declaredName"):
                by_name[e.get("declaredName")].append(e.id)
        for name, ids in by_name.items():
            if len(ids) > 1:
                for i in ids:
                    others = ", ".join(o for o in ids if o != i)
                    self.add(rule, i, fill(rule, name=name) + f" (also: {others})")

    def check_unusedDefinition(self, rule):
        referenced = set()
        for e in self.elements.values():
            referenced.update(v for v in (e.get("type"), e.get("general")) if v)
        for e in self.candidates(rule):
            name = e.get("declaredName")
            if not name or e.id in referenced:
                continue
            if self.index.mentions(name) <= 1:
                self.add(rule, e.id, fill(rule, name=name))

    def check_emptyDefinition(self, rule):
        content = defaultdict(int)
        for e in self.elements.values():
            if e.type not in ("Documentation", "Comment", "MetadataUsage"):
                content[e.get("owner")] += 1
        for e in self.candidates(rule):
            if e.get("declaredName") and not content[e.id] and not e.get("general"):
                self.add(rule, e.id, fill(rule, name=e.get("declaredName")))

    def check_restrictedFeatures(self, rule):
        restricted = {e.get("owner") for e in self.elements.values()
                      if e.type == "MetadataUsage" and e.get("type") == rule.trigger}
        if not restricted:
            return
        usages = [e.id for e in self.elements.values()
                  if e.type.endswith("Usage") and (e.get("type") in restricted or e.get("general") in restricted)]
        for u in usages:
            for f in self.elements.values():
                if f.get("owner") != u or not f.type.endswith("Usage") or f.type in SKIPPED_TYPES:
                    continue
                if not f.get("declaredName"):
                    continue          # written as ':>> name': a pure redefinition
                props = self.model.element_properties(None, "ownedRedefinition", id=f.id)
                if not any(p.values for p in props):
                    self.add(rule, f.id, fill(rule, name=f.get("declaredName")))

    # Ports and connections ---------------------------------------------------

    CONNECTORS = ("BindingConnectorAsUsage", "ConnectionUsage", "InterfaceUsage",
                  "FlowUsage", "SuccessionFlowUsage", "AllocationUsage")

    def _connector_ends(self):
        """For each owner: the ends of the connectors it owns, as feature chains.

        `bind p = inner.q` gives [[owner::p], [owner::inner, Def::q]]. Names are
        unquoted so they compare with element ids.
        """
        if hasattr(self, "_ends"):
            return self._ends
        unquote = lambda s: str(s).replace("'", "")

        def values(element_id, prop):
            return [v for p in self.model.element_properties(None, prop, id=element_id) for v in p.values]

        ends = defaultdict(list)
        for e in self.elements.values():
            if e.type not in self.CONNECTORS:
                continue
            for feature in values(e.id, "relatedFeature"):
                fid = getattr(feature, "id", None)
                chain = values(fid, "chainingFeature") if fid else []
                ends[unquote(e.get("owner"))].append([unquote(v) for v in (chain or [feature])])
        self._ends = ends
        return ends

    def _owned(self, kind):
        owned = defaultdict(list)
        for e in self.elements.values():
            if e.type == kind:
                owned[(e.get("owner") or "").replace("'", "")].append(e)
        return owned

    def check_boundaryPortDelegation(self, rule):
        ends, ports, parts = self._connector_ends(), self._owned("PortUsage"), self._owned("PartUsage")
        for owner in self.candidates(rule):
            oid = owner.id.replace("'", "")
            if not parts.get(oid):
                continue                      # a leaf has nothing to delegate to
            used = {chain[0] for chain in ends.get(oid, [])}
            for port in ports.get(oid, []):
                if port.id.replace("'", "") not in used:
                    self.add(rule, port.id, fill(rule, name=port.get("declaredName")))

    def check_connectedPorts(self, rule):
        ends, ports, parts = self._connector_ends(), self._owned("PortUsage"), self._owned("PartUsage")
        for owner in self.candidates(rule):
            oid = owner.id.replace("'", "")
            chains = ends.get(oid, [])
            for part in parts.get(oid, []):
                pid = part.id.replace("'", "")
                connected = {c[1].split("::")[-1] for c in chains if len(c) > 1 and c[0] == pid}
                for port in ports.get((part.get("type") or "").replace("'", ""), []):
                    name = port.get("declaredName")
                    if name and name not in connected:
                        self.add(rule, part.id,
                                 fill(rule, name=f"{part.get('declaredName')}.{name}"))

    def check_semanticReview(self, rule):
        pass                          # listed in the summary for the reviewer

    # -----------------------------------------------------------------------

    def run(self, rules, waivers):
        for rule in rules:
            check = getattr(self, "check_" + rule.kind, None)
            if check is None:
                print(f"warning: rule {rule.name} has unknown kind {rule.kind}", file=sys.stderr)
                continue
            check(rule)
        by_rule = defaultdict(list)
        for rule_name, element, reason, waiver_id in waivers:
            by_rule[rule_name].append((element, reason, waiver_id))
        for f in self.findings:
            for element, reason, waiver_id in by_rule.get(f.rule.name, []):
                if reason and f.element and (f.element == element or f.element.startswith(element + "::")):
                    f.waived_by = reason
                    break
        for rule_name, element, reason, waiver_id in waivers:
            if not reason:
                fake = Rule(id="waiver", name="waiverReason", kind="waiver", severity="error",
                            text="waiver for '{name}' has no reason")
                self.add(fake, element, fill(fake, name=rule_name))
        return self.findings


# ---------------------------------------------------------------------------
# Reporting
# ---------------------------------------------------------------------------

def rel(path):
    try:
        return os.path.relpath(path)
    except ValueError:
        return path


def gh_escape(text):
    return text.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")


def report_text(findings):
    for f in findings:
        loc = f"{rel(f.location.path)}:{f.location.line}" if f.location else "<model>"
        print(f"{loc}: {f.severity}: [{f.rule.name}] {f.message}")


def read_file_list(path):
    """Paths listed one per line (e.g. the files changed in a pull request)."""
    with open(path, encoding="utf-8") as fh:
        return {os.path.normpath(line.strip()) for line in fh if line.strip()}


def annotated(findings, only=None):
    """The findings to annotate: all, or only those in the listed files."""
    if only is None:
        return list(findings)
    return [f for f in findings if f.location and os.path.normpath(rel(f.location.path)) in only]


def report_github(findings):
    level = {"error": "error", "warning": "warning", "info": "notice"}
    for f in findings:
        props = f"title={f.rule.name}"
        if f.location:
            props = f"file={rel(f.location.path)},line={f.location.line},{props}"
        print(f"::{level[f.severity]} {props}::{gh_escape(f.message)}")


def summary_markdown(rules, active, waived, files):
    out = ["## Model rules", ""]
    counts = Counter(f.severity for f in active)
    out.append(f"Checked **{len(files)}** files against **{len(rules)}** rules from the model: "
               f"**{counts['error']}** errors, **{counts['warning']}** warnings, "
               f"**{counts['info']}** notes, **{len(waived)}** waived.")
    out += ["", "| Rule | Kind | Severity | Findings | Source |", "|---|---|---|---|---|"]
    per_rule = Counter(f.rule.name for f in active)
    for r in rules:
        n = "review" if r.kind == "semanticReview" else per_rule.get(r.name, 0)
        out.append(f"| `{r.name}` | {r.kind} | {r.severity} | {n} | {r.source or ''} |")
    review = [r for r in rules if r.kind == "semanticReview"]
    if review:
        out += ["", "### For the reviewer", "These rules need judgment and are not checked automatically:", ""]
        out += [f"- [ ] {r.text} ({r.source})" for r in review]
    if waived:
        out += ["", "### Waived", ""]
        out += [f"- `{f.rule.name}` on `{f.element}`: {f.waived_by}" for f in waived]
    if active:
        out += ["", "<details><summary>All findings</summary>", ""]
        for f in active:
            loc = f"{rel(f.location.path)}:{f.location.line}" if f.location else ""
            out.append(f"- **{f.severity}** `{f.rule.name}` {loc}: {f.message}")
        out += ["", "</details>"]
    return "\n".join(out) + "\n"


# ---------------------------------------------------------------------------

def collect(paths, excludes):
    files = []
    for p in paths:
        p = Path(p)
        candidates = [p] if p.is_file() else sorted(p.rglob("*.sysml")) + sorted(p.rglob("*.kerml"))
        for c in candidates:
            r = rel(str(c))
            if not any(fnmatch.fnmatch(r, g) or fnmatch.fnmatch(str(c), g) for g in excludes):
                files.append(str(c))
    return files


@dataclass
class CheckResult:
    rules: list
    findings: list
    model: object
    elements: dict
    index: SourceIndex


def check(model_files, rule_files):
    """Parse the model with the rule files, run every rule, return the findings.

    Returns None when the files contain no rules.
    """
    from opensysml import Connection

    files = list(rule_files) + [f for f in model_files if f not in rule_files]
    model = Connection().parse_sources(files)
    elements = {e.id: e for e in model.query()}
    index = SourceIndex(files)
    rules = read_rules(model, elements)
    if not rules:
        return None
    checker = Checker(model, elements, index, set(rule_files), list(model.diagnostics))
    findings = checker.run(rules, read_waivers(model, elements))
    findings.sort(key=lambda f: (-SEVERITY_ORDER[f.severity], f.location.path if f.location else "",
                                 f.location.line if f.location else 0))
    return CheckResult(rules, findings, model, elements, index)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("model", nargs="+", help="model files or folders")
    ap.add_argument("--rules", nargs="+", default=[], help="rule library and rule files or folders")
    ap.add_argument("--exclude", action="append", default=[], help="glob of files to leave out")
    ap.add_argument("--format", choices=["text", "github"], default="text")
    ap.add_argument("--summary", help="write a Markdown summary to this file")
    ap.add_argument("--json", help="write all findings as JSON to this file")
    ap.add_argument("--fail-on", choices=["error", "warning", "info", "never"], default="error")
    ap.add_argument("--annotate-only", metavar="LIST_FILE",
                    help="with --format github: annotate only findings in the files listed here "
                         "(one path per line, e.g. the files changed in a pull request). "
                         "The summary, the JSON and --fail-on still cover the whole model.")
    args = ap.parse_args(argv)

    rule_files = collect(args.rules, args.exclude)
    model_files = [f for f in collect(args.model, args.exclude) if f not in rule_files]
    if not model_files:
        print("no model files found", file=sys.stderr)
        return 2
    result = check(model_files, rule_files)
    if result is None:
        print("no model_rules::Rule usages found: pass the rule files with --rules", file=sys.stderr)
        return 2
    rules, findings = result.rules, result.findings
    active = [f for f in findings if not f.waived_by]
    waived = [f for f in findings if f.waived_by]

    if args.format == "github":
        only = read_file_list(args.annotate_only) if args.annotate_only else None
        shown = annotated(active, only)
        report_github(shown)
        if len(shown) < len(active):
            print(f"{len(active) - len(shown)} findings in unchanged files: see the summary",
                  file=sys.stderr)
    else:
        report_text(active)
    summary = summary_markdown(rules, active, waived, model_files)
    if args.summary:
        with open(args.summary, "a", encoding="utf-8") as fh:
            fh.write(summary)
    if args.json:
        with open(args.json, "w", encoding="utf-8") as fh:
            json.dump([{
                "rule": f.rule.name, "kind": f.rule.kind, "severity": f.severity,
                "message": f.message, "element": f.element,
                "file": rel(f.location.path) if f.location else None,
                "line": f.location.line if f.location else None,
                "waived": f.waived_by,
            } for f in findings], fh, indent=2)

    counts = Counter(f.severity for f in active)
    print(f"\n{len(model_files)} files, {len(rules)} rules: {counts['error']} errors, "
          f"{counts['warning']} warnings, {counts['info']} notes, {len(waived)} waived", file=sys.stderr)
    if args.fail_on != "never":
        limit = SEVERITY_ORDER[args.fail_on]
        if any(SEVERITY_ORDER[f.severity] >= limit for f in active):
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
