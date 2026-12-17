package model_rules_checker {
    doc /*
     * The model-rules checker, described as a system: who uses it, what it
     * must do, how it is built, and which test models verify it. The checker
     * checks this model with its own rules.
     */

    private import ScalarValues::*;

    // ===============================================================
    // Items: what flows through the checker
    // ===============================================================

    item def SysmlSource {
        doc /* A textual SysML v2 file: model, rule file or test model. */
    }
    item def ParsedModel {
        doc /* The resolved model: elements, relationships, diagnostics. */
    }
    item def RuleSet {
        doc /* The Rule usages read from the model, with their attribute values. */
    }
    item def WaiverSet {
        doc /* The Waiver usages read from the model: rule, annotated element, reason. */
    }
    item def Finding {
        doc /* One violation: rule, severity, message, element, file and line. */
        attribute severity : String;
        attribute text : String;
        attribute isWaived : Boolean;
    }
    item def Report {
        doc /* Findings as console text, GitHub annotations, Markdown summary and JSON. */
    }

    // ===============================================================
    // Ports, from the sender's perspective (receivers use ~)
    // ===============================================================

    port def SourcePort {
        doc /* Sends SysML v2 source files. */
        out item source : SysmlSource;
    }
    port def ModelPort {
        doc /* Sends the parsed, resolved model. */
        out item model : ParsedModel;
    }
    port def RulePort {
        doc /* Sends the rules read from the model. */
        out item rules : RuleSet;
    }
    port def WaiverPort {
        doc /* Sends the waivers read from the model. */
        out item waivers : WaiverSet;
    }
    port def FindingPort {
        doc /* Sends findings. */
        out item findings : Finding[*];
    }
    port def ReportPort {
        doc /* Sends the report to whoever reads it. */
        out item report : Report;
    }

    // ===============================================================
    // Context: the checker and the parties around it
    // ===============================================================

    part def Modeler {
        doc /* Writes the model and fixes findings, locally or in a pull request. */
        port changes : SourcePort;
        port reading : ~ReportPort;
    }
    part def RuleAuthor {
        doc /* Writes and maintains rules, waivers and test models, all in SysML v2. */
        port ruleFiles : SourcePort;
    }
    part def Reviewer {
        doc /* Reviews pull requests; works through the semanticReview checklist. */
        port reading : ~ReportPort;
    }
    part def CiPipeline {
        doc /* GitHub Actions: runs the checker on every push and pull request. */
        port pushes : ~SourcePort;        // changes from modelers and rule authors
        port checkout : SourcePort;
        port annotations : ~ReportPort;
        port pullRequest : ReportPort;    // findings shown at the changed lines
    }
    part def SysmlParser {
        doc /* OpenSysML (Apache-2.0): parses and resolves SysML v2. Not part of the checker. */
        port parsed : ModelPort;
        port sources : ~SourcePort;
    }

    // ===============================================================
    // The checker
    // ===============================================================

    part def ParserAdapter {
        doc /* Hands the source files to the parser and gets the resolved model back. */
        port sourcesIn : ~SourcePort;
        port toParser : SourcePort;
        port fromParser : ~ModelPort;
        port modelOut : ModelPort;
    }
    part def SourceIndex {
        doc /* Finds file and line of each element in the source text, for annotations. */
        port sourcesIn : ~SourcePort;
    }
    part def RuleReader {
        doc /* Reads every model_rules::Rule usage and its attribute values from the model. */
        port modelIn : ~ModelPort;
        port rulesOut : RulePort;
    }
    part def WaiverReader {
        doc /* Reads every model_rules::Waiver usage: rule, annotated element, reason. */
        port modelIn : ~ModelPort;
        port waiversOut : WaiverPort;
    }
    part def RuleEngine {
        doc /* Runs one fixed check per rule kind and applies the waivers. */
        port modelIn : ~ModelPort;
        port rulesIn : ~RulePort;
        port waiversIn : ~WaiverPort;
        port findingsOut : FindingPort;
    }
    part def Reporter {
        doc /* Turns findings into console text, GitHub annotations, a summary and JSON. */
        port findingsIn : ~FindingPort;
        port reportOut : ReportPort;
    }

    part def ModelRulesChecker {
        doc /* Checks a SysML v2 model against the rules written in the model itself. */
        port sourcesIn : ~SourcePort;
        port toParser : SourcePort;
        port fromParser : ~ModelPort;
        port reportOut : ReportPort;

        part parserAdapter : ParserAdapter;
        part sourceIndex : SourceIndex;
        part ruleReader : RuleReader;
        part waiverReader : WaiverReader;
        part ruleEngine : RuleEngine;
        part reporter : Reporter;

        // Delegation through the boundary
        bind sourcesIn = parserAdapter.sourcesIn;
        bind sourcesIn = sourceIndex.sourcesIn;
        bind toParser = parserAdapter.toParser;
        bind fromParser = parserAdapter.fromParser;
        bind reportOut = reporter.reportOut;

        // Between siblings
        interface parserAdapter.modelOut to ruleReader.modelIn;
        interface parserAdapter.modelOut to waiverReader.modelIn;
        interface parserAdapter.modelOut to ruleEngine.modelIn;
        interface ruleReader.rulesOut to ruleEngine.rulesIn;
        interface waiverReader.waiversOut to ruleEngine.waiversIn;
        interface ruleEngine.findingsOut to reporter.findingsIn;
    }

    part def CheckerContext {
        doc /* The checker in use: in a pull request on GitHub. */
        part checker : ModelRulesChecker;
        part parser : SysmlParser;
        part pipeline : CiPipeline;
        part modeler : Modeler;
        part ruleAuthor : RuleAuthor;
        part reviewer : Reviewer;

        interface pipeline.checkout to checker.sourcesIn;
        interface checker.toParser to parser.sources;
        interface parser.parsed to checker.fromParser;
        interface checker.reportOut to pipeline.annotations;
        interface modeler.changes to pipeline.pushes;
        interface ruleAuthor.ruleFiles to pipeline.pushes;
        interface pipeline.pullRequest to modeler.reading;
        interface pipeline.pullRequest to reviewer.reading;
    }

    part context : CheckerContext;

    // ===============================================================
    // Use cases
    // ===============================================================

    use case def CheckOnPush {
        doc /* On every push and pull request, CI checks the model and annotates the changed lines. */
        subject checker : ModelRulesChecker;
        actor pipeline : CiPipeline;
        actor modeler : Modeler;
        objective {
            doc /* Every finding is visible at its line before the pull request is merged. */
        }
    }
    use case def CheckLocally {
        doc /* A modeler runs the checker on the own machine before pushing. */
        subject checker : ModelRulesChecker;
        actor modeler : Modeler;
        objective {
            doc /* The modeler sees the same findings as CI, before CI does. */
        }
    }
    use case def AddRule {
        doc /* A rule author adds or changes a rule in SysML v2, without touching the checker. */
        subject checker : ModelRulesChecker;
        actor ruleAuthor : RuleAuthor;
        objective {
            doc /* The new rule is active on the next run, and a test model shows what it finds. */
        }
    }
    use case def WaiveFinding {
        doc /* A modeler deviates from a rule on purpose and says why. */
        subject checker : ModelRulesChecker;
        actor modeler : Modeler;
        actor reviewer : Reviewer;
        objective {
            doc /* The deviation no longer fails the build, and the reason stays visible for review. */
        }
    }

    use case checkOnPush : CheckOnPush;
    use case checkLocally : CheckLocally;
    use case addRule : AddRule;
    use case waiveFinding : WaiveFinding;

    // ===============================================================
    // Requirements
    // ===============================================================

    requirement def CheckerRequirement {
        doc /* A requirement on the model-rules checker. */
        subject checker : ModelRulesChecker;
    }

    package requirements {
        doc /* What the checker shall do. */

        requirement rulesFromModel : CheckerRequirement {
            doc /* The checker shall take every rule from the model it checks; it shall contain no rule of its own. */
        }
        requirement languageConformance : CheckerRequirement {
            doc /* The checker shall report every parser diagnostic on the element it occurs in. */
        }
        requirement namingConvention : CheckerRequirement {
            doc /* The checker shall report every declared name of an appliesTo element that does not match the rule's pattern. */
        }
        requirement requiredDocumentation : CheckerRequirement {
            doc /* The checker shall report every appliesTo element without a doc comment, and say when it has a plain comment instead. */
        }
        requirement importVisibility : CheckerRequirement {
            doc /* The checker shall report every import whose visibility does not match the rule's pattern. */
        }
        requirement uniqueDefinitionName : CheckerRequirement {
            doc /* The checker shall report every appliesTo definition whose name is declared more than once. */
        }
        requirement unusedDefinition : CheckerRequirement {
            doc /* The checker shall report every appliesTo definition that nothing uses or specializes. */
        }
        requirement emptyDefinition : CheckerRequirement {
            doc /* The checker shall report every appliesTo definition with no members and no specialization. */
        }
        requirement restrictedFeatures : CheckerRequirement {
            doc /* The checker shall report every new feature in a usage of a definition marked with the rule's trigger. */
        }
        requirement boundaryPortDelegation : CheckerRequirement {
            doc /* The checker shall report every port of an appliesTo element with inner parts that no connector owned by that element uses. */
        }
        requirement connectedPorts : CheckerRequirement {
            doc /* The checker shall report every port of a part used inside an appliesTo element that no connector owned by that element uses. */
        }
        requirement waivers : CheckerRequirement {
            doc /* The checker shall switch a rule off for a waived element and everything it owns, keep the finding visible as waived, and report a waiver without a reason. */
        }
        requirement reporting : CheckerRequirement {
            doc /* The checker shall report findings with file and line as console text, GitHub annotations, a Markdown summary and JSON. */
        }
        requirement semanticReview : CheckerRequirement {
            doc /* The checker shall list every semanticReview rule in the summary as a checklist for the reviewer. */
        }
        requirement annotateChangedFiles : CheckerRequirement {
            doc /* In a pull request, the checker shall annotate only findings in the changed files, while the summary, the JSON and the exit code still cover the whole model. */
        }
    }

    satisfy requirements::rulesFromModel by context.checker;
    satisfy requirements::languageConformance by context.checker;
    satisfy requirements::namingConvention by context.checker;
    satisfy requirements::requiredDocumentation by context.checker;
    satisfy requirements::importVisibility by context.checker;
    satisfy requirements::uniqueDefinitionName by context.checker;
    satisfy requirements::unusedDefinition by context.checker;
    satisfy requirements::emptyDefinition by context.checker;
    satisfy requirements::restrictedFeatures by context.checker;
    satisfy requirements::waivers by context.checker;
    satisfy requirements::reporting by context.checker;
    satisfy requirements::semanticReview by context.checker;
    satisfy requirements::annotateChangedFiles by context.checker;
    satisfy requirements::boundaryPortDelegation by context.checker;
    satisfy requirements::connectedPorts by context.checker;

    // ===============================================================
    // Verification: the test models in tests/cases
    // ===============================================================

    verification def TestModel {
        doc /*
         * Runs tests/run_tests.py on one test model. Passes when every
         * ExpectFinding is met, no ExpectNoFinding is violated and no finding
         * is unexpected.
         */
        subject checker : ModelRulesChecker;
        attribute caseFile : String;
    }

    verification def ScriptTest {
        doc /* Runs a test script from tests/ against the checker. Passes when the script reports OK. */
        subject checker : ModelRulesChecker;
        attribute script : String;
    }

    package verification_cases {
        doc /* One verification per test model in tests/cases, and one per test script. */
        verification annotationTest : ScriptTest {
            :>> script = "tests/test_annotations.py";
            objective { verify requirements::annotateChangedFiles; }
        }

        verification namingCases : TestModel {
            :>> caseFile = "tests/cases/naming.sysml";
            objective { verify requirements::namingConvention; }
        }
        verification portCases : TestModel {
            :>> caseFile = "tests/cases/ports.sysml";
            objective { verify requirements::boundaryPortDelegation; verify requirements::connectedPorts; }
        }
        verification documentationCases : TestModel {
            :>> caseFile = "tests/cases/documentation.sysml";
            objective { verify requirements::requiredDocumentation; }
        }
        verification importCases : TestModel {
            :>> caseFile = "tests/cases/imports.sysml";
            objective { verify requirements::importVisibility; }
        }
        verification duplicateCases : TestModel {
            :>> caseFile = "tests/cases/duplicates.sysml";
            objective { verify requirements::uniqueDefinitionName; }
        }
        verification hygieneCases : TestModel {
            :>> caseFile = "tests/cases/hygiene.sysml";
            objective {
                verify requirements::unusedDefinition;
                verify requirements::emptyDefinition;
            }
        }
        verification restrictedCases : TestModel {
            :>> caseFile = "tests/cases/restricted.sysml";
            objective { verify requirements::restrictedFeatures; }
        }
        verification waiverCases : TestModel {
            :>> caseFile = "tests/cases/waivers.sysml";
            objective { verify requirements::waivers; }
        }
        verification languageCases : TestModel {
            :>> caseFile = "tests/cases/language.sysml";
            objective { verify requirements::languageConformance; }
        }
    }
}
