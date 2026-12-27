namespace Origo.Bifrost.Inventory;

using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Inventory.Costing;
using Microsoft.Inventory.Item;
using Origo.Bifrost;

/// <summary>
/// Inventory.CostToGL.Post. Runs report 1002 when Adjust Cost was run with postToGL false.
/// </summary>
codeunit 10076861 "Cost To GL Post Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    /// <summary>Checks whether the existing costing domain and Item write gates are enabled.</summary>
    procedure IsEnabled(): Boolean
    var
        DomainGate: Codeunit "Inventory Domain Gate ori";
    begin
        exit(DomainGate.IsEnabled("Inventory Domain ori"::Costing, Database::Item, true, true));
    end;

    /// <summary>Runs the existing costing operation after its domain gate succeeds.</summary>
    /// <param name="Argument">Carries the request and receives the existing response.</param>
    /// <summary>Refuses unsupported filters before confirmation. A valid item filter, including one that matches nothing, counts as one run.</summary>
    procedure ValidateForConfirm(var Argument: Record "Message Argument ori"): Boolean
    var
        DomainGate: Codeunit "Inventory Domain Gate ori";
        RequestJson: JsonObject;
    begin
        if not DomainGate.AssertEnabled(Argument, "Inventory Domain ori"::Costing, Database::Item, true, true) then
            exit(false);
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        RequestJson := Argument.GetRequestJson();
        if not CheckUnsupportedParameters(Argument, RequestJson) then
            exit(false);
        exit(CheckFilters(Argument, RequestJson));
    end;

    /// <summary>Returns the confirmation text for a request that ValidateForConfirm accepted.</summary>
    procedure GetConfirmSummary(var Argument: Record "Message Argument ori"): Text
    var
        Pending: Record "Post Value Entry to G/L";
        RequestJson: JsonObject;
        ItemFilter: Text;
        DateFilter: Text;
        Filters: Text;
        AllCountLbl: Label 'G/L posting, all pending value entries: %1', Comment = '%1 = number of entries; is-IS=fjárhagsbókun, allar óbókaðar virðisfærslur: %1';
        FilteredCountLbl: Label 'G/L posting, pending value entries: %1, %2', Comment = '%1 = number of entries, %2 = parameter names with filters; is-IS=fjárhagsbókun, óbókaðar virðisfærslur: %1, %2';
        AllLbl: Label 'G/L posting, all pending value entries', Comment = 'is-IS=fjárhagsbókun, allar óbókaðar virðisfærslur';
        FilteredLbl: Label 'G/L posting, pending value entries, %1', Comment = '%1 = parameter names with filters; is-IS=fjárhagsbókun, óbókaðar virðisfærslur, %1';
    begin
        RequestJson := Argument.GetRequestJson();
        ItemFilter := ReadText(RequestJson, 'itemNoFilter');
        DateFilter := ReadText(RequestJson, 'postingDateFilter');
        if ItemFilter <> '' then
            Filters := 'itemNoFilter ' + ItemFilter;
        if DateFilter <> '' then begin
            if Filters <> '' then
                Filters += ', ';
            Filters += 'postingDateFilter ' + DateFilter;
        end;
        if not Pending.ReadPermission() then begin
            if Filters = '' then
                exit(AllLbl);
            exit(StrSubstNo(FilteredLbl, Filters));
        end;
        if ItemFilter <> '' then
            Pending.SetFilter("Item No.", ItemFilter);
        if DateFilter <> '' then
            Pending.SetFilter("Posting Date", DateFilter);
        if Filters = '' then
            exit(StrSubstNo(AllCountLbl, Pending.Count()));
        exit(StrSubstNo(FilteredCountLbl, Pending.Count(), Filters));
    end;

    local procedure CheckFilters(var Argument: Record "Message Argument ori"; RequestJson: JsonObject): Boolean
    var
        ParameterName: Text;
        Serialized: Text;
        Token: JsonToken;
        FormatErr: Label '%1 must be a JSON string.', Comment = '%1 = parameter name; is-IS=%1 verður að vera JSON-strengur.';
        BadFilterErr: Label '%1 is not a valid Business Central filter: %2', Comment = '%1 = parameter name, %2 = error text; is-IS=%1 er ekki gild Business Central sía: %2';
        TextExpectedLbl: Label 'A JSON string containing a Business Central filter, or an empty string.', Comment = 'is-IS=JSON-strengur með Business Central-síu eða tómur strengur.';
        FilterExpectedLbl: Label 'A valid Business Central filter on the item number or posting date.', Comment = 'is-IS=Gild Business Central sía á vörunúmer eða bókunardagsetningu.';
        NextStepLbl: Label 'Correct the filter and send the request again. Nothing was posted.', Comment = 'is-IS=Leiðréttu síuna og sendu beiðnina aftur. Ekkert var bókað.';
    begin
        foreach ParameterName in RequestJson.Keys() do
            if ParameterName in ['itemNoFilter', 'postingDateFilter'] then begin
                RequestJson.Get(ParameterName, Token);
                Token.WriteTo(Serialized);
                if not Token.IsValue() or not Serialized.StartsWith('"') then begin
                    Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(FormatErr, ParameterName), CopyStr(ParameterName, 1, 250), Serialized, TextExpectedLbl, NextStepLbl);
                    exit(false);
                end;
                if not TrySetPendingFilter(ParameterName, Token.AsValue().AsText()) then begin
                    Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(BadFilterErr, ParameterName, GetLastErrorText()), CopyStr(ParameterName, 1, 250), Token.AsValue().AsText(), FilterExpectedLbl, NextStepLbl);
                    exit(false);
                end;
            end;
        exit(true);
    end;

    [TryFunction]
    local procedure TrySetPendingFilter(ParameterName: Text; FilterText: Text)
    var
        Pending: Record "Post Value Entry to G/L";
    begin
        if FilterText = '' then
            exit;
        if ParameterName = 'itemNoFilter' then
            Pending.SetFilter("Item No.", FilterText)
        else
            Pending.SetFilter("Posting Date", FilterText);
        if Pending.ReadPermission() then
            if Pending.IsEmpty() then
                exit;
    end;

    local procedure AddUnusedJournalWarnings(var Argument: Record "Message Argument ori"; RequestJson: JsonObject)
    var
        LedgerSetup: Record "General Ledger Setup";
        Response: JsonObject;
        Warnings: JsonArray;
        Warning: JsonObject;
        ParameterName: Text;
        Sent: Text;
        UnusedLbl: Label '%1 %2 was not used, because General Ledger Setup does not require a journal template.', Comment = '%1 = parameter name, %2 = value sent; is-IS=%1 %2 var ekki notað, þar sem fjárhagsgrunnur krefst ekki bókarsniðmáts.';
        UnusedNextStepLbl: Label 'Leave out %1. The posting does not use it while General Ledger Setup does not require a journal template.', Comment = '%1 = parameter name; is-IS=Slepptu %1. Bókunin notar það ekki meðan fjárhagsgrunnur krefst ekki bókarsniðmáts.';
    begin
        if LedgerSetup.Get() then
            if LedgerSetup."Journal Templ. Name Mandatory" then
                exit;
        foreach ParameterName in RequestJson.Keys() do
            if ParameterName in ['journalTemplateName', 'journalBatchName'] then begin
                Sent := ReadText(RequestJson, ParameterName);
                if Sent <> '' then begin
                    Clear(Warning);
                    Warning.Add('code', 'InvalidParameter');
                    Warning.Add('message', StrSubstNo(UnusedLbl, ParameterName, Sent));
                    Warning.Add('parameter', ParameterName);
                    Warning.Add('nextStep', StrSubstNo(UnusedNextStepLbl, ParameterName));
                    Warnings.Add(Warning);
                end;
            end;
        if Warnings.Count() = 0 then
            exit;
        Response := Argument.GetResponseJson();
        Response.Add('warnings', Warnings);
        Argument.SetResponseJson(Response);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        Process: Codeunit "Inventory Write Process ori";
        RequestJson: JsonObject;
    begin
        if not ValidateForConfirm(Argument) then
            exit;
        RequestJson := Argument.GetRequestJson();
        Process.SetOperation('CostToGLPost');
        Process.SetCostPostingSelection(ReadText(RequestJson, 'itemNoFilter'), ReadText(RequestJson, 'postingDateFilter'),
            CopyStr(ReadText(RequestJson, 'journalTemplateName'), 1, 10), CopyStr(ReadText(RequestJson, 'journalBatchName'), 1, 10));
        // Posting is an independent transaction, including when the caller requests Omit Commit.
        Commit();
        if not Process.Run(Argument) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::BusinessCentralError, GetLastErrorText(), '', '', '', '');
            exit;
        end;
        AddUnusedJournalWarnings(Argument, RequestJson);
    end;

    /// <summary>Returns the Item table used by the existing selection contract.</summary>
    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::Item);
    end;

    /// <summary>Returns the existing costing selection description.</summary>
    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Post inventory value entries that are not yet posted to the general ledger.', Comment = 'is-IS=Bókar virðisfærslur birgða sem ekki hafa verið bókaðar á fjárhag.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    /// <summary>Returns the existing costing discovery keywords.</summary>
    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'post inventory cost,general ledger,cost posting', Comment = 'is-IS=bóka birgðakostnað,fjárhagur,kostnaðarbókun';
    begin
        exit(KeywordsLbl);
    end;

    local procedure CheckUnsupportedParameters(var Argument: Record "Message Argument ori"; RequestJson: JsonObject): Boolean
    var
        ParameterName: Text;
        UnknownErr: Label 'The parameter is not supported by this operation.', Comment = 'is-IS=Færibreytan er ekki studd af þessari aðgerð.';
        ExpectedLbl: Label 'Only parameters listed in this message contract.', Comment = 'is-IS=Aðeins færibreytur sem eru taldar upp í samningi þessara skilaboða.';
        NextStepLbl: Label 'Remove the unsupported parameter and send the request again. Nothing was run.', Comment = 'is-IS=Fjarlægðu óstuddu færibreytuna og sendu beiðnina aftur. Ekkert var keyrt.';
    begin
        foreach ParameterName in RequestJson.Keys() do
            if ParameterName in ['documentNoFilter'] then begin
                Argument.RespondWithError("Bifrost Error Code ori"::UnknownParameter, UnknownErr, CopyStr(ParameterName, 1, 250), '', ExpectedLbl, NextStepLbl);
                exit(false);
            end;
        exit(true);
    end;

    local procedure ReadText(RequestJson: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        if not RequestJson.Get(Name, Token) then
            exit('');
        if Token.IsValue() then
            exit(Token.AsValue().AsText());
        exit('');
    end;

    /// <summary>Describes the existing costing execution.</summary>
    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Posts selected pending inventory costs to G/L per entry and returns actual posted and remaining counts.', Comment = 'is-IS=Bókar valinn óbókaðan birgðakostnað á fjárhag fyrir hverja færslu og skilar raunfjölda bókaðra og eftirstandandi færslna. (bóka birgðakostnað, fjárhagur, kostnaðarbókun).';
    begin
        exit(DescriptionLbl);
    end;

    /// <summary>Identifies this operation as an inbound write.</summary>
    procedure GetMessageDirection(): Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    /// <summary>Returns the envelope chapter for the existing costing operation.</summary>
    /// <param name="Envelope">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    begin
        Clear(Envelope);
        Envelope.ReadFrom('{"subject":{"use":"notUsed","forms":[],"description":"Subject is not read by this operation."},"dataRequired":false,"version":"1.0","contentType":"text/json"}');
        exit(true);
    end;

    /// <summary>Returns the target chapter for the existing costing operation.</summary>
    /// <param name="Target">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        Clear(Target);
        Target.ReadFrom('[]');
        exit(true);
    end;

    /// <summary>Returns the parameters chapter for the existing costing operation.</summary>
    /// <param name="Parameters">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Parameter: JsonObject;
    begin
        Clear(Parameters);
        Parameter := ContractMgt.Parameter('itemNoFilter', 'string', false, 'Item number filter in Business Central filter syntax; only matching pending value entries are selected.');
        Parameter.Add('default', '');
        Parameters.Add(Parameter);
        Clear(Parameter);
        Parameter := ContractMgt.Parameter('postingDateFilter', 'string', false, 'Posting date filter in Business Central filter syntax, for example 01-01-26..31-01-26; combined with itemNoFilter, only matching pending value entries are selected. documentNoFilter is not a filter and is refused.');
        Parameter.Add('default', '');
        Parameters.Add(Parameter);
        Parameters.Add(ContractMgt.Parameter('journalTemplateName', 'string', false, 'G/L journal template name required when General Ledger Setup requires a journal template.'));
        Parameters.Add(ContractMgt.Parameter('journalBatchName', 'string', false, 'G/L journal batch with a number series, required with journalTemplateName.'));
        Parts.AddExpectedCountParameter(Parts.CountUnitCostToGL(), Parameters);
        exit(true);
    end;

    /// <summary>Returns the response chapter for the existing costing operation.</summary>
    /// <param name="Response">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetResponse(var Response: JsonObject): Boolean
    begin
        Clear(Response);
        Response.ReadFrom('{"contentType":"text/json","fields":[{"name":"status","type":"string","description":"Success after native posting completes; inspect the counts for entries not posted."},{"name":"itemNoFilter","type":"string","description":"Applied item filter."},{"name":"postingDateFilter","type":"string","description":"Applied posting date filter."},{"name":"postedValueEntryCount","type":"integer","description":"Selected pending value entries removed by successful native posting."},{"name":"remainingValueEntryCount","type":"integer","description":"Selected pending value entries still not posted; review the native posting setup and entries."},{"name":"posted","type":"boolean","description":"True only when at least one selected pending value entry was posted."},{"name":"warnings","type":"array","description":"Present only when journalTemplateName or journalBatchName was sent and not used because General Ledger Setup does not require a journal template. One entry per name with code InvalidParameter, message, parameter and nextStep."}]}');
        exit(true);
    end;

    /// <summary>Returns the errors chapter for the existing costing operation.</summary>
    /// <param name="Errors">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractParts: Codeunit "Inventory Contract Parts ori";
    begin
        Clear(Errors);
        Errors.ReadFrom('[{"code":"InvalidParameterFormat","when":"itemNoFilter or postingDateFilter is not a JSON string.","fix":"Use the reported parameter, expected format and nextStep. Nothing is posted."},{"code":"InvalidParameter","when":"itemNoFilter or postingDateFilter is not a valid Business Central filter.","fix":"Correct the filter and send the request again. Nothing is posted."},{"code":"PermissionDenied","when":"The inventory posting token is missing.","fix":"Assign Inv. Posting Gate in addition to native posting permissions."},{"code":"BusinessCentralError","when":"Native posting or selection fails.","fix":"Correct the native setup or selected entries. If journal templates are mandatory, supply journalTemplateName and journalBatchName with a number series."}]');
        ContractParts.AddUnknownParameterError(Errors);
        exit(true);
    end;

    /// <summary>Returns the effect chapter for the existing costing operation.</summary>
    /// <param name="Effect">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
        Changes: JsonToken;
    begin
        Clear(Effect);
        Effect.ReadFrom('{"effect":"irreversible","writes":true,"posts":true,"changes":"Posts matching pending value entries to G/L with native per-entry posting. Both filters are applied. Commits the caller transaction before an isolated posting run; Omit Commit does not suppress this posting boundary. postedValueEntryCount and remainingValueEntryCount report the actual selected queue outcome.","idempotent":false,"permissionSet":"BIFROST Full ori","preconditions":["The company Costing domain and existing posting gate permit execution.","Standard report setup and caller permissions permit execution."]}');
        Effect.Get('changes', Changes);
        Effect.Replace('changes', Changes.AsValue().AsText() + ' ' + ConfirmationCountNote());
        Parts.AddCountUnit(Parts.CountUnitCostToGL(), Effect);
        exit(true);
    end;

    /// <summary>Returns the metering chapter for the existing costing operation.</summary>
    /// <param name="Metering">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        Clear(Metering);
        exit(false);
    end;

    /// <summary>Returns the related chapter for the existing costing operation.</summary>
    /// <param name="Related">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetRelated(var Related: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Related);
        Related.Add(ContractMgt.RelatedEntry('Inventory.AdjustCost.Run', 'Use it first to adjust item costs; with postToGL true it also posts the adjustments to the general ledger in the same run.'));
        exit(true);
    end;

    /// <summary>Returns the workflow chapter for the existing costing operation.</summary>
    /// <param name="Workflow">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        Clear(Workflow);
        exit(false);
    end;

    /// <summary>Returns the examples chapter for the existing costing operation.</summary>
    /// <param name="Examples">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Examples);
        Examples.Add(ContractMgt.Example(
            'Post pending inventory cost for one item',
            '{"type":"Inventory.CostToGL.Post","data":{"expectedCount":1,"itemNoFilter":"1000","postingDateFilter":""}}',
            '{"status":"Success","itemNoFilter":"1000","postingDateFilter":"","posted":true,"postedValueEntryCount":1,"remainingValueEntryCount":0}'));
        exit(true);
    end;

    /// <summary>Returns the overview chapter for the existing costing operation.</summary>
    /// <param name="Overview">Receives this contract chapter.</param>
    /// <returns>True when this chapter is supplied.</returns>
    procedure GetOverview(var Overview: Text): Boolean
    var
        OverviewLbl: Label 'Posts selected pending inventory value entries to G/L using native per-entry posting. The response reports actual posted and remaining counts.', Comment = 'is-IS=Bókar valdar óbókaðar virðisfærslur birgða á fjárhag með innbyggðri bókun fyrir hverja færslu. Svarið sýnir raunfjölda bókaðra og eftirstandandi færslna.';
    begin
        Overview := OverviewLbl;
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    var
        NotesLbl: Label 'itemNoFilter and postingDateFilter are combined before posting; empty filters select all pending entries. documentNoFilter is not a parameter and is refused as UnknownParameter: the document number is not a selection filter. Native per-entry posting uses each entry document number. If G/L journal templates are mandatory, send journalTemplateName and journalBatchName with a valid number series. This Post call commits before its isolated native posting run even under Omit Commit. Success means the run completed: posted is true only if postedValueEntryCount is positive; remainingValueEntryCount identifies entries still requiring attention. No eligible entries returns posted=false and zero counts.', Comment = 'is-IS=itemNoFilter og postingDateFilter eru sameinaðar áður en bókað er; tómar síur velja allar óbókaðar færslur. documentNoFilter er ekki færibreyta og er hafnað með UnknownParameter: fylgiskjalsnúmer er ekki valsía. Innbyggð bókun fyrir hverja færslu notar fylgiskjalsnúmer færslunnar. Ef fjárhagsbókarsniðmát er skylda skaltu senda journalTemplateName og journalBatchName með gildri númeraröð. Þetta Post kall staðfestir færsluna fyrir einangraða innbyggða bókun, einnig með Omit Commit. Success merkir að keyrslu lauk: posted er aðeins true ef postedValueEntryCount er jákvætt; remainingValueEntryCount sýnir færslur sem enn þarfnast athugunar. Engar gjaldgengar færslur skila posted=false og núllfjölda.';
    begin
        Notes := NotesLbl;
        Notes += ' ' + ConfirmationCountNote();
        exit(true);
    end;


    local procedure ConfirmationCountNote(): Text
    var
        CountNoteLbl: Label 'Omitting expectedCount returns a confirmation preview only when the company setting Require Irreversible Confirm is enabled, with or without a subject. When confirmation is not required, omitting expectedCount runs the operation immediately after normal validation and permission checks. expectedCount counts the one posting run (1), not the items or value entries selected by the filters. It does not bound the number of entries changed. The confirmation text does not show the subject. It names how many pending value entries the filters select (all pending value entries when no filter is sent; the number is left out without read permission on them) and each filter sent. A filter that is not a JSON string or is not a valid filter is refused before confirmation, and nothing is posted. A journalTemplateName or journalBatchName sent while General Ledger Setup does not require a journal template is not used: the posting runs and the Success answer names each one in warnings.', Locked = true;
    begin
        exit(CountNoteLbl);
    end;
}
