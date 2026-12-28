namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Transfer;
using Origo.Bifrost;

/// <summary>
/// stagingId and output of Inventory.TransferOrder.Create (#416). Foundation's public Staged Lines ori reads, checks, applies
/// and consumes the staged file. This codeunit adds what belongs to a transfer line: the values a record must hold, the
/// existence and blocked checks of the lines array, and the fields that a record may not set.
/// </summary>
codeunit 10076971 "Transfer Create Staged ori"
{
    Access = Internal;

    var
        StagedLines: Codeunit "Staged Lines ori";
        NoOfRecords: Integer;
        StagingIdSent: Boolean;
        OutputStaged: Boolean;
        ItemNoTok: Label 'ItemNo_', Locked = true;
        QuantityTok: Label 'Quantity', Locked = true;
        VariantCodeTok: Label 'VariantCode', Locked = true;
        UnitOfMeasureCodeTok: Label 'UnitofMeasureCode', Locked = true;

    /// <summary>
    /// Reads output and stagingId, loads the staged file and checks every record. The problems collected before are answered
    /// with the problems of the records. Nothing is written.
    /// </summary>
    /// <param name="RequestJson">The request.</param>
    /// <param name="Argument">Collects the problems and receives the error response.</param>
    /// <returns>True when the request may go on; false when the error response is set.</returns>
    procedure ReadRequest(RequestJson: JsonObject; var Argument: Record "Message Argument ori"): Boolean
    var
        Parts: Codeunit "Inventory Contract Parts ori";
        ProblemsBefore: Integer;
        ProblemCount: Integer;
        RecordsReadable: Boolean;
        RecordsInvalidErr: Label '%1 problem(s) in the staged records. Nothing was created.', Comment = '%1 = number of problems, is-IS=%1 vandamál í vistuðu færslunum. Ekkert var stofnað.';
    begin
        if not StagedLines.ReadOutput(RequestJson, OutputStaged, Argument) then
            exit(false);
        StagingIdSent := StagedLines.HasStagingId(RequestJson);
        if not StagingIdSent then
            exit(true);
        ProblemsBefore := Argument.GetCollectedErrorsJson().Count();
        if not StagedLines.Load(RequestJson, NoOfRecords, Argument) then
            exit(false);
        // Precheck also refuses for a problem collected before; the records are readable when it adds none of its own.
        RecordsReadable := StagedLines.Precheck(Database::"Transfer Line", Argument) or (Argument.GetCollectedErrorsJson().Count() = ProblemsBefore);
        if RecordsReadable then
            CheckRecords(Argument);
        ProblemCount := Argument.GetCollectedErrorsJson().Count();
        if ProblemCount = 0 then
            exit(true);
        if ProblemsBefore > 0 then
            Parts.RespondToProblems(Argument)
        else
            Argument.RespondWithCollectedErrors("Bifrost Error Code ori"::InvalidLine, StrSubstNo(RecordsInvalidErr, ProblemCount));
        exit(false);
    end;

    /// <summary>Collects the refusal of output staged in a request that has no lines to store.</summary>
    /// <param name="NoOfInlineLines">The number of entries in lines.</param>
    /// <param name="Argument">Collects the problem.</param>
    procedure CheckOutputHasLines(NoOfInlineLines: Integer; var Argument: Record "Message Argument ori")
    var
        OutputNoLinesErr: Label 'output staged needs lines or stagingId. This request has no lines to stage.', Comment = 'is-IS=output staged krefst lines eða stagingId. Þessi beiðni hefur engar línur til að vista.';
        OutputNoLinesExpectedTxt: Label 'output inline, or a request with lines or stagingId', Comment = 'is-IS=output inline, eða beiðni með lines eða stagingId';
        OutputNoLinesNextStepTxt: Label 'Send the lines in lines or in a staged file, or leave output out.', Comment = 'is-IS=Sendu línurnar í lines eða í vistaðri skrá, eða slepptu output.';
    begin
        if OutputStaged and not StagingIdSent and (NoOfInlineLines = 0) then
            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, OutputNoLinesErr, 'output', 'staged', OutputNoLinesExpectedTxt, OutputNoLinesNextStepTxt);
    end;

    /// <summary>Whether the lines come from a staged file.</summary>
    /// <returns>True when the request sends stagingId.</returns>
    procedure HasStagedInput(): Boolean
    begin
        exit(StagingIdSent);
    end;

    /// <summary>
    /// Creates one transfer line for every record and then takes the staged file. An error is raised, so that the caller's
    /// transaction rolls back the order and brings the file back.
    /// </summary>
    /// <param name="TransferHeader">The new transfer order.</param>
    /// <param name="Argument">Receives the record context and a raised error.</param>
    procedure InsertLines(TransferHeader: Record "Transfer Header"; var Argument: Record "Message Argument ori")
    var
        TransferLine: Record "Transfer Line";
        RecRef: RecordRef;
        FixedOrder: List of [Integer];
        RecordIndex: Integer;
    begin
        // The order in which the lines array validates its values.
        FixedOrder.Add(TransferLine.FieldNo("Item No."));
        FixedOrder.Add(TransferLine.FieldNo("Variant Code"));
        FixedOrder.Add(TransferLine.FieldNo("Unit of Measure Code"));
        FixedOrder.Add(TransferLine.FieldNo(Quantity));
        FixedOrder.Add(TransferLine.FieldNo("Shipment Date"));
        FixedOrder.Add(TransferLine.FieldNo(Description));
        for RecordIndex := 1 to NoOfRecords do begin
            StagedLines.SetRecordContext(RecordIndex, Argument);
            Clear(TransferLine);
            TransferLine.Init();
            TransferLine."Document No." := TransferHeader."No.";
            TransferLine."Line No." := RecordIndex * 10000;
            RecRef.GetTable(TransferLine);
            StagedLines.Apply(RecRef, RecordIndex, FixedOrder, Argument);
            RecRef.SetTable(TransferLine);
            RecRef.Close();
            StagedLines.SetRecordContext(RecordIndex, Argument);
            TransferLine.Insert(true);
        end;
        StagedLines.Consume(Argument);
    end;

    /// <summary>Adds the created lines to the answer, inline or as a new staged file, and the count when stagingId or output staged is used.</summary>
    /// <param name="LinesArray">The created lines.</param>
    /// <param name="ResponseJson">The answer.</param>
    procedure AddLinesToResponse(LinesArray: JsonArray; var ResponseJson: JsonObject)
    begin
        if OutputStaged then
            StagedLines.AddStagedOutput(LinesArray, 'transfer-order-lines.json', 'Inventory.TransferOrder.Create', ResponseJson)
        else
            ResponseJson.Add('lines', LinesArray);
        if StagingIdSent or OutputStaged then
            ResponseJson.Add('noOfLines', LinesArray.Count());
        if StagingIdSent then
            ResponseJson.Add('stagingConsumed', true);
    end;

    /// <summary>Help: the fields of a transfer line that a record may not send because they come from the header.</summary>
    /// <returns>The jsonNames.</returns>
    procedure GetHeaderFieldNames() FieldNames: List of [Text]
    begin
        FieldNames.AddRange('TransferfromCode', 'TransfertoCode', 'InTransitCode', 'DirectTransfer', 'Status');
    end;

    /// <summary>
    /// Help: the fields that only posting, or a calculation from other fields on the same line, fills in. A field that a user
    /// can change on the line of an open transfer order is not on the list.
    /// </summary>
    /// <returns>The jsonNames.</returns>
    procedure GetMaintainedFieldNames() FieldNames: List of [Text]
    begin
        // Filled in by posting.
        FieldNames.AddRange('QuantityShipped', 'QuantityReceived', 'Qty_ShippedBase', 'Qty_ReceivedBase', 'Qty_inTransit', 'Qty_inTransitBase', 'CompletelyShipped', 'CompletelyReceived', 'DerivedFromLineNo_', 'PostedShippedTotalCO2e');
        // Calculated from the quantities and the unit of measure code of the line.
        FieldNames.AddRange('QuantityBase', 'OutstandingQuantity', 'OutstandingQty_Base', 'Qty_toShipBase', 'Qty_toReceiveBase', 'Qty_perUnitofMeasure', 'Qty_RoundingPrecision', 'Qty_RoundingPrecisionBase');
    end;

    local procedure CheckRecords(var Argument: Record "Message Argument ori")
    var
        HeaderFields: List of [Text];
        MaintainedFields: List of [Text];
        FieldsObject: JsonObject;
        RecordIndex: Integer;
    begin
        HeaderFields := GetHeaderFieldNames();
        MaintainedFields := GetMaintainedFieldNames();
        for RecordIndex := 1 to NoOfRecords do begin
            FieldsObject := StagedLines.GetRecord(RecordIndex, Argument);
            CheckRefusedFields(RecordIndex, FieldsObject, HeaderFields, MaintainedFields, Argument);
            CheckValues(RecordIndex, FieldsObject, Argument);
        end;
    end;

    local procedure CheckRefusedFields(RecordIndex: Integer; FieldsObject: JsonObject; HeaderFields: List of [Text]; MaintainedFields: List of [Text]; var Argument: Record "Message Argument ori")
    var
        FieldKey: Text;
        HeaderFieldErr: Label 'Record %1 sends %2. A transfer line takes this value from the header of the order, never from the record.', Comment = '%1 = 1-based record index, %2 = jsonName, is-IS=Færsla %1 sendir %2. Millifærslulína fær þetta gildi úr haus pöntunarinnar, aldrei úr færslunni.';
        HeaderFieldExpectedTxt: Label 'no field that comes from the header', Comment = 'is-IS=enginn reitur sem kemur úr hausnum';
        HeaderFieldNextStepTxt: Label 'Remove this field from the record. The parameters of the request set the header.', Comment = 'is-IS=Fjarlægðu þennan reit úr færslunni. Færibreytur beiðninnar stilla hausinn.';
        MaintainedFieldErr: Label 'Record %1 sends %2. Business Central fills in this field itself, by posting or by calculation.', Comment = '%1 = 1-based record index, %2 = jsonName, is-IS=Færsla %1 sendir %2. Business Central fyllir sjálft út þennan reit, við bókun eða með útreikningi.';
        MaintainedFieldExpectedTxt: Label 'a field that a user can change on the line', Comment = 'is-IS=reitur sem notandi getur breytt í línunni';
        MaintainedFieldNextStepTxt: Label 'Remove this field from the record. Business Central sets it.', Comment = 'is-IS=Fjarlægðu þennan reit úr færslunni. Business Central setur hann.';
    begin
        foreach FieldKey in FieldsObject.Keys() do
            if HeaderFields.Contains(FieldKey) then
                Argument.AddError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(HeaderFieldErr, RecordIndex, FieldKey), ParameterName(RecordIndex, FieldKey), GetText(FieldsObject, FieldKey), HeaderFieldExpectedTxt, HeaderFieldNextStepTxt)
            else
                if MaintainedFields.Contains(FieldKey) then
                    Argument.AddError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(MaintainedFieldErr, RecordIndex, FieldKey), ParameterName(RecordIndex, FieldKey), GetText(FieldsObject, FieldKey), MaintainedFieldExpectedTxt, MaintainedFieldNextStepTxt);
    end;

    // The rules and error codes of the lines array: Item No. and Quantity are required, a quantity of 0 is allowed, and a blank
    // variant or unit of measure is not looked up. Staged Lines ori has already checked the value formats and text lengths.
    local procedure CheckValues(RecordIndex: Integer; FieldsObject: JsonObject; var Argument: Record "Message Argument ori")
    var
        Item: Record Item;
        ItemVariant: Record "Item Variant";
        ItemUnitOfMeasure: Record "Item Unit of Measure";
        ItemNo: Text;
        VariantCode: Text;
        UnitOfMeasureCode: Text;
        ItemNotFoundErr: Label 'Item "%1" was not found.', Comment = '%1 = item no., is-IS=Vara "%1" fannst ekki.';
        ItemBlockedErr: Label 'Item "%1" is blocked.', Comment = '%1 = item no., is-IS=Vara "%1" er læst.';
        VariantNotFoundErr: Label 'Variant "%1" was not found for item "%2".', Comment = '%1 = variant code, %2 = item no., is-IS=Afbrigði "%1" fannst ekki fyrir vöruna "%2".';
        UomNotFoundErr: Label 'Unit of measure "%1" does not exist for item "%2".', Comment = '%1 = unit of measure code, %2 = item no., is-IS=Mælieining "%1" er ekki til fyrir vöruna "%2".';
        NotBlockedExpectedTxt: Label 'an item that is not blocked', Comment = 'is-IS=vara sem er ekki læst';
        NotBlockedNextStepTxt: Label 'Unblock the item, or send the number of one that is not blocked.', Comment = 'is-IS=Afléttu læsingunni á vörunni, eða sendu númer vöru sem er ekki læst.';
    begin
        ItemNo := GetText(FieldsObject, ItemNoTok);
        if ItemNo = '' then
            AddMissing(RecordIndex, ItemNoTok, Argument)
        else begin
            Item.SetLoadFields("No.", Blocked);
            if not Item.Get(ItemNo) then
                AddNotFound(RecordIndex, ItemNoTok, StrSubstNo(ItemNotFoundErr, ItemNo), ItemNo, Item.TableCaption(), Item.TableName(), Argument)
            else
                if Item.Blocked then
                    Argument.AddError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(ItemBlockedErr, ItemNo), ParameterName(RecordIndex, ItemNoTok), ItemNo, NotBlockedExpectedTxt, NotBlockedNextStepTxt);
        end;
        if GetText(FieldsObject, QuantityTok) = '' then
            AddMissing(RecordIndex, QuantityTok, Argument);
        if ItemNo = '' then
            exit;
        VariantCode := GetText(FieldsObject, VariantCodeTok);
        if VariantCode <> '' then begin
            ItemVariant.SetLoadFields("Item No.", Code);
            if not ItemVariant.Get(ItemNo, VariantCode) then
                AddNotFound(RecordIndex, VariantCodeTok, StrSubstNo(VariantNotFoundErr, VariantCode, ItemNo), VariantCode, ItemVariant.TableCaption(), ItemVariant.TableName(), Argument);
        end;
        UnitOfMeasureCode := GetText(FieldsObject, UnitOfMeasureCodeTok);
        if UnitOfMeasureCode <> '' then begin
            ItemUnitOfMeasure.SetLoadFields("Item No.", Code);
            if not ItemUnitOfMeasure.Get(ItemNo, UnitOfMeasureCode) then
                AddNotFound(RecordIndex, UnitOfMeasureCodeTok, StrSubstNo(UomNotFoundErr, UnitOfMeasureCode, ItemNo), UnitOfMeasureCode, ItemUnitOfMeasure.TableCaption(), ItemUnitOfMeasure.TableName(), Argument);
        end;
    end;

    local procedure AddMissing(RecordIndex: Integer; FieldKey: Text; var Argument: Record "Message Argument ori")
    var
        RequiredErr: Label '%1 is required in every record.', Comment = '%1 = jsonName, is-IS=%1 vantar. Reiturinn verður að vera í hverri færslu.';
        RequiredExpectedTxt: Label 'a value that is not null or empty', Comment = 'is-IS=gildi sem er hvorki null né tómt';
        RequiredNextStepTxt: Label 'Send a value for %1.', Comment = '%1 = the parameter, for example stagingId[2].fields.Quantity, is-IS=Sendu gildi fyrir %1.';
    begin
        Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(RequiredErr, FieldKey), ParameterName(RecordIndex, FieldKey), '', RequiredExpectedTxt, StrSubstNo(RequiredNextStepTxt, ParameterName(RecordIndex, FieldKey)));
    end;

    local procedure AddNotFound(RecordIndex: Integer; FieldKey: Text; ErrorText: Text; Received: Text; TableCaptionText: Text; TableNameText: Text; var Argument: Record "Message Argument ori")
    var
        ExistingExpectedTxt: Label 'an existing %1', Comment = '%1 = table caption, is-IS=%1 sem er til';
        ExistingNextStepTxt: Label 'Look the value up with Data.Records.Get on table %1 and send one that exists.', Comment = '%1 = table name (the object name Data.Records.Get takes), is-IS=Flettu gildinu upp með Data.Records.Get í töflunni %1 og sendu gildi sem er til.';
    begin
        Argument.AddError("Bifrost Error Code ori"::RecordNotFound, ErrorText, ParameterName(RecordIndex, FieldKey), Received, StrSubstNo(ExistingExpectedTxt, TableCaptionText), StrSubstNo(ExistingNextStepTxt, TableNameText));
    end;

    local procedure ParameterName(RecordIndex: Integer; FieldKey: Text): Text
    var
        ParameterTok: Label 'stagingId[%1].fields.%2', Comment = '%1 = 1-based record index, %2 = jsonName', Locked = true;
    begin
        exit(StrSubstNo(ParameterTok, RecordIndex, FieldKey));
    end;

    local procedure GetText(FieldsObject: JsonObject; FieldKey: Text): Text
    var
        Token: JsonToken;
    begin
        if FieldsObject.Get(FieldKey, Token) then
            if Token.IsValue() then
                if not Token.AsValue().IsNull() then
                    exit(Token.AsValue().AsText().Trim());
        exit('');
    end;
}
