namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Transfer;
using Microsoft.Inventory.Location;
using Origo.Bifrost;

/// <summary>
/// Implementation of Inventory.TransferOrder.Create.
/// </summary>
codeunit 10076902 "Transfer Order Create Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    procedure IsEnabled(): Boolean
    var
        DomainGate: Codeunit "Inventory Domain Gate ori";
    begin
        exit(DomainGate.IsEnabled("Inventory Domain ori"::TransferOrders, Database::"Transfer Header", true, false));
    end;

    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Transfer Header");
    end;

    procedure GetDescription() Description: Text[250]
    var
        DescriptionLbl: Label 'Creates a new transfer order with from/to locations, dates, optional Direct Transfer and optional lines.', Comment = 'is-IS=Býr til millifærslupöntun með birgðageymslum, dagsetningum og valkvæðum línum. (millifærslupöntun, flytja birgðir, flutningur milli birgðageymslna, flytja vörur í aðra birgðageymslu, birgðaflutningur, færa birgðir til).';
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'transfer order, move stock, transfer between locations, move goods to another warehouse, stock transfer, relocate inventory', Comment = 'is-IS=millifærslupöntun, flytja birgðir, flutningur milli birgðageymslna, flytja vörur í aðra birgðageymslu, birgðaflutningur, færa birgðir til';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Creates a new transfer order header and optional lines; use TransferOrder.Release or Post after creation.', Comment = 'is-IS=Býr til nýja millifærslupöntun og valkvæðar línur; notaðu TransferOrder.Release eða Post eftir stofnun.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Envelope := Parts.GetEnvelope('Inventory.TransferOrder.Create');
        exit(true);
    end;

    procedure GetTarget(var Target: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        // Foundation reads these paths for strict validation even when no target chapter is published.
        // Preserve the formerly accepted, ignored data keys without presenting an existing order as a selector (#372).
        Target.Add(ContractMgt.TargetEntry('data.documentNo, data.transferOrderNo, data.no', 'string', ''));
        Target.Add(ContractMgt.TargetEntry('data.systemId, data.recordSystemId, data.id', 'string', ''));
        exit(false);
    end;

    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Parameters := Parts.GetParameters('Inventory.TransferOrder.Create');
        exit(true);
    end;

    procedure GetResponse(var Response: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Response := Parts.GetResponse('Inventory.TransferOrder.Create');
        exit(true);
    end;

    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Errors := Parts.GetErrors('Inventory.TransferOrder.Create');
        exit(true);
    end;

    procedure GetEffect(var Effect: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Effect := Parts.GetEffect('Inventory.TransferOrder.Create');
        exit(true);
    end;

    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    procedure GetRelated(var Related: JsonArray): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Related := Parts.GetRelated('Inventory.TransferOrder.Create');
        exit(true);
    end;

    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Workflow := Parts.GetWorkflow('Inventory.TransferOrder.Create');
        exit(Workflow.Keys().Count() > 0);
    end;

    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Parts: Codeunit "Inventory Contract Parts ori";
        ParameterExample1Lbl: Label 'Create a transfer with a line; use your own locations, item and unit of measure', Comment = 'is-IS=Stofna flutning með línu; notaðu eigin birgðageymslur, vöru og mælieiningu';
    begin
        Examples := Parts.GetExamples('Inventory.TransferOrder.Create');
        Examples.Add(ContractMgt.Example(ParameterExample1Lbl, '{"type":"Inventory.TransferOrder.Create","data":{"transferFromCode":"BLUE","transferToCode":"RED","directTransfer":true,"lines":[{"itemNo":"XITEM","quantity":2,"unitOfMeasureCode":"PCS"}]}}', '{"status":"Success","documentNo":"TO000456","statusAfter":"Open"}'));
        exit(Examples.Count() > 0);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Overview := Parts.GetOverview('Inventory.TransferOrder.Create');
        exit(Overview <> '');
    end;

    procedure GetNotes(var Notes: Text): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
    begin
        Notes := Parts.GetNotes('Inventory.TransferOrder.Create');
        exit(Notes <> '');
    end;

    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        TransferHeader: Record "Transfer Header";
        Location: Record Location;
        DomainGate: Codeunit "Inventory Domain Gate ori";
        RequestValueReader: Codeunit "Request Value Reader ori";
        Parts: Codeunit "Inventory Contract Parts ori";
        CreateProcess: Codeunit "Transfer Order Create Proc ori";
        StagedInput: Codeunit "Transfer Create Staged ori";
        RequestJson: JsonObject;
        Lines: JsonArray;
        TransferFromCode: Code[10];
        TransferToCode: Code[10];
        InTransitCode: Code[10];
        ExternalDocNo: Code[35];
        PostingDate: Date;
        ShipmentDate: Date;
        ReceiptDate: Date;
        DirectTransfer: Boolean;
        HasLines: Boolean;
        MissingInTransitErr: Label 'inTransitCode must be specified when directTransfer is false.', Comment = 'is-IS=inTransitCode verður að vera tilgreint þegar directTransfer er false.';
        FieldWriteRestrictedErr: Label 'Field %1 is restricted for write. Cannot use value ''%2''.', Comment = '%1 = field caption, %2 = field value, is-IS=Ritun í reitinn %1 er takmörkuð. Ekki má nota gildið ''%2''.';
        ReadOk: Boolean;
        MissingLocationErr: Label '%1 %2 was not found.', Comment = '%1 = parameter name, %2 = location code; is-IS=%1 %2 fannst ekki.';
        LocationExpectedTxt: Label 'An existing location code appropriate for this transfer.', Comment = 'is-IS=Staðsetningarkóði sem er til og á við um þennan flutning.';
        LocationNextStepTxt: Label 'Correct the from, to and in-transit locations and every reported request value.', Comment = 'is-IS=Leiðréttu uppruna-, áfangastaðar- og millifærslustaðsetningar og öll tilgreind gildi beiðninnar.';
    begin
        if not DomainGate.AssertEnabled(Argument, "Inventory Domain ori"::TransferOrders, Database::"Transfer Header", true, false) then
            exit;
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        RequestJson := Argument.GetRequestJson();

        TransferFromCode := CopyStr(Parts.ReadRequestText(RequestJson, 'transferFromCode', Argument, true, 10), 1, 10);
        TransferToCode := CopyStr(Parts.ReadRequestText(RequestJson, 'transferToCode', Argument, true, 10), 1, 10);
        InTransitCode := CopyStr(Parts.ReadRequestText(RequestJson, 'inTransitCode', Argument, false, 10), 1, 10);
        ExternalDocNo := CopyStr(Parts.ReadRequestText(RequestJson, 'externalDocumentNo', Argument, false, 35), 1, 35);
        ReadOk := RequestValueReader.TryReadBoolean(Argument, RequestJson, 'directTransfer', false, DirectTransfer);
        if ReadOk and (not DirectTransfer) and (InTransitCode = '') then
            Argument.AddError("Bifrost Error Code ori"::MissingParameter, MissingInTransitErr, 'inTransitCode', '<missing>', LocationExpectedTxt, LocationNextStepTxt);
        if not RequestValueReader.TryReadDate(Argument, RequestJson, 'postingDate', false, PostingDate) then
            ReadOk := false;
        if not RequestValueReader.TryReadDate(Argument, RequestJson, 'shipmentDate', false, ShipmentDate) then
            ReadOk := false;
        if not RequestValueReader.TryReadDate(Argument, RequestJson, 'receiptDate', false, ReceiptDate) then
            ReadOk := false;
        if (TransferFromCode <> '') and not Location.Get(TransferFromCode) then
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingLocationErr, 'transferFromCode', TransferFromCode), 'transferFromCode', TransferFromCode, LocationExpectedTxt, LocationNextStepTxt);
        if (TransferToCode <> '') and not Location.Get(TransferToCode) then
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingLocationErr, 'transferToCode', TransferToCode), 'transferToCode', TransferToCode, LocationExpectedTxt, LocationNextStepTxt);
        if (InTransitCode <> '') and not Location.Get(InTransitCode) then
            Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingLocationErr, 'inTransitCode', InTransitCode), 'inTransitCode', InTransitCode, LocationExpectedTxt, LocationNextStepTxt);
        if not StagedInput.ReadRequest(RequestJson, Argument) then
            exit;
        if not StagedInput.HasStagedInput() then begin
            if not RequestValueReader.TryReadLines(RequestJson, Lines, HasLines, Argument) then
                ReadOk := false
            else
                StagedInput.CheckOutputHasLines(Lines.Count(), Argument);
            if HasLines then
                if not RequestValueReader.PrecheckTransferLines(Lines, Argument) then
                    ReadOk := false;
        end;
        if Parts.RespondToProblems(Argument) or not ReadOk then
            exit;
        if RequestValueReader.IsFieldWriteRestricted(Database::"Transfer Header", TransferHeader.FieldNo("Transfer-from Code")) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(FieldWriteRestrictedErr, TransferHeader.FieldCaption("Transfer-from Code"), TransferFromCode), 'transferFromCode', TransferFromCode, LocationExpectedTxt, LocationNextStepTxt);
            exit;
        end;
        if RequestValueReader.IsFieldWriteRestricted(Database::"Transfer Header", TransferHeader.FieldNo("Transfer-to Code")) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(FieldWriteRestrictedErr, TransferHeader.FieldCaption("Transfer-to Code"), TransferToCode), 'transferToCode', TransferToCode, LocationExpectedTxt, LocationNextStepTxt);
            exit;
        end;
        if PostingDate = 0D then
            PostingDate := WorkDate();

        CreateProcess.Configure(TransferFromCode, TransferToCode, InTransitCode, DirectTransfer, ExternalDocNo);
        CreateProcess.ConfigureDates(PostingDate, ShipmentDate, ReceiptDate);
        CreateProcess.ConfigureStaged(StagedInput);
        if HasLines then
            CreateProcess.ConfigureLines(Lines);
        // An error on a staged record is not caught: Foundation rolls the call back and names the record and the field in the answer.
        if Argument."Omit Commit" or StagedInput.HasStagedInput() then
            CreateProcess.Run(Argument)
        else
            if not CreateProcess.Run(Argument) then
                Argument.RespondWithLastError();
    end;
}
