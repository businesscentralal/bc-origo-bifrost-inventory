namespace Origo.Bifrost.Inventory;

using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Posting;
using Origo.Bifrost;

/// <summary>
/// Inventory.Reclassification.Post. Posts a reclassification journal batch through Item Jnl.-Post Batch.
/// </summary>
codeunit 10076888 "Reclass Post Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    Access = Internal;

    var
        ConfirmName: Text;

    /// <summary>Returns TEMPLATE|BATCH as resolved by the last successful validation.</summary>
    procedure GetConfirmName(): Text
    begin
        exit(ConfirmName);
    end;

    procedure IsEnabled(): Boolean
    var
        DomainGate: Codeunit "Inventory Domain Gate ori";
    begin
        exit(DomainGate.IsEnabled("Inventory Domain ori"::Reclassification, Database::"Item Journal Line", false, true));
    end;

    procedure GetFilterTableNo(): Integer
    begin
        exit(Database::"Item Journal Line");
    end;

    procedure GetDescription(): Text[250]
    var
        DescriptionLbl: Label 'Posts an item reclassification journal. This is not a transfer order.', Comment = 'is-IS=Bókar endurflokkunarbók vöru. Þetta er ekki millifærslupöntun. (bóka endurflokkun).';
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'reclassification journal, post reclassification', Comment = 'is-IS=endurflokkunarbók, bóka endurflokkun';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionDescriptionLbl: Label 'Posts a reclassification journal. Does not create a transfer order.', Comment = 'is-IS=Bókar endurflokkunarbók. Býr ekki til millifærslupöntun.';
    begin
        exit(SelectionDescriptionLbl);
    end;

    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    /// <summary>Checks the reclassification template and batch before confirmation or posting.</summary>
    procedure ValidateForConfirm(var Argument: Record "Message Argument ori"): Boolean
    var
        JournalTemplate: Record "Item Journal Template";
        ItemJournalLine: Record "Item Journal Line";
        NativeJournal: Codeunit "Inventory Native Journal ori";
        DomainGate: Codeunit "Inventory Domain Gate ori";
        Parts: Codeunit "Inventory Contract Parts ori";
        RequestJson: JsonObject;
        TemplateName: Code[10];
        BatchName: Code[10];
        MissingJournalErr: Label 'Journal template %1 was not found.', Comment = '%1 = template name; is-IS=Bókarsniðmátið %1 fannst ekki.';
        WrongTypeErr: Label 'Journal template %1 is not a Transfer template.', Comment = '%1 = template name; is-IS=Bókarsniðmátið %1 er ekki af gerðinni Transfer.';
        TransferExpectedLbl: Label 'an existing Transfer journal template', Comment = 'is-IS=fyrirliggjandi bókarsniðmát af gerðinni Transfer';
        TransferNextLbl: Label 'Use a reclassification journal template of type Transfer; use the dedicated posting type for other journals.', Comment = 'is-IS=Notaðu endurflokkunarbókarsniðmát af gerðinni Transfer; notaðu viðeigandi bókunartegund fyrir aðrar bækur.';
        BatchExpectedLbl: Label 'a nonempty Transfer journal batch that passes native posting', Comment = 'is-IS=millifærslubókarkeyrsla með línum sem stenst hefðbundna bókun';
        BatchNextLbl: Label 'Check the selected batch and correct the posting error before retrying.', Comment = 'is-IS=Athugaðu valda bókarkeyrslu og leiðréttu bókunarvilluna áður en reynt er aftur.';
        EmptyBatchErr: Label 'Reclassification batch %1 %2 has no lines.', Comment = '%1 = template, %2 = batch, is-IS=Endurflokkunarkeyrsla %1 %2 hefur engar línur.';
    begin
        if not DomainGate.AssertEnabled(Argument, "Inventory Domain ori"::Reclassification, Database::"Item Journal Line", false, true) then begin
            Parts.CompleteOlderDomainRefusal(Argument);
            exit(false);
        end;
        if not NativeJournal.AssertItemPostingPermission(Argument) then
            exit(false);
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        RequestJson := Argument.GetRequestJson();
        if RequestJson.Contains('journalTemplateName') then
            TemplateName := CopyStr(Parts.ReadRequestText(RequestJson, 'journalTemplateName', Argument, true, 10), 1, 10)
        else
            if RequestJson.Contains('templateName') then
                TemplateName := CopyStr(Parts.ReadRequestText(RequestJson, 'templateName', Argument, true, 10), 1, 10)
            else
                TemplateName := CopyStr(Parts.ReadRequestText(RequestJson, 'journalTemplateName', Argument, true, 10), 1, 10);
        if Parts.RespondToProblems(Argument) then
            exit(false);
        if RequestJson.Contains('journalBatchName') then
            BatchName := CopyStr(Parts.ReadRequestText(RequestJson, 'journalBatchName', Argument, true, 10), 1, 10)
        else
            if RequestJson.Contains('batchName') then
                BatchName := CopyStr(Parts.ReadRequestText(RequestJson, 'batchName', Argument, true, 10), 1, 10)
            else
                BatchName := CopyStr(Parts.ReadRequestText(RequestJson, 'journalBatchName', Argument, true, 10), 1, 10);
        if Parts.RespondToProblems(Argument) then
            exit(false);
        if not JournalTemplate.Get(TemplateName) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingJournalErr, TemplateName), 'journalTemplateName', TemplateName, TransferExpectedLbl, TransferNextLbl);
            exit(false);
        end;
        if JournalTemplate.Type <> JournalTemplate.Type::Transfer then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(WrongTypeErr, TemplateName), 'journalTemplateName', TemplateName, TransferExpectedLbl, TransferNextLbl);
            exit(false);
        end;
        ItemJournalLine.SetRange("Journal Template Name", TemplateName);
        ItemJournalLine.SetRange("Journal Batch Name", BatchName);
        if NativeJournal.HasNoPostableLines(ItemJournalLine) then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(EmptyBatchErr, TemplateName, BatchName), 'journalBatchName', BatchName, BatchExpectedLbl, BatchNextLbl);
            exit(false);
        end;
        ConfirmName := TemplateName + '|' + BatchName;
        exit(true);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    var
        NativeJournal: Codeunit "Inventory Native Journal ori";
        Parts: Codeunit "Inventory Contract Parts ori";
        Process: Codeunit "Inventory Write Process ori";
        RequestJson: JsonObject;
        BatchExpectedLbl: Label 'a nonempty Transfer journal batch that passes native posting', Comment = 'is-IS=millifærslubókarkeyrsla með línum sem stenst hefðbundna bókun';
        BatchNextLbl: Label 'Check the selected batch and correct the posting error before retrying.', Comment = 'is-IS=Athugaðu valda bókarkeyrslu og leiðréttu bókunarvilluna áður en reynt er aftur.';
        BatchName: Code[10];
    begin
        if not ValidateForConfirm(Argument) then
            exit;
        RequestJson := Argument.GetRequestJson();
        if RequestJson.Contains('journalBatchName') then
            BatchName := CopyStr(Parts.ReadRequestText(RequestJson, 'journalBatchName', Argument, false, 10), 1, 10)
        else
            if RequestJson.Contains('batchName') then
                BatchName := CopyStr(Parts.ReadRequestText(RequestJson, 'batchName', Argument, false, 10), 1, 10);
        Process.SetJournalType("Item Journal Template Type"::Transfer);
        if Argument."Omit Commit" then
            Process.Run(Argument)
        else
            if not Process.Run(Argument) then begin
                if Argument.HasCollectedErrors() then begin
                    NativeJournal.RespondWithFailure(Argument);
                    exit;
                end;
                Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, GetLastErrorText(), 'journalBatchName', BatchName, BatchExpectedLbl, BatchNextLbl);
                exit;
            end;
        AddPostCompat(Argument);
    end;

    local procedure AddPostCompat(var Argument: Record "Message Argument ori")
    var
        Response: JsonObject;
        Token: JsonToken;
    begin
        Response := Argument.GetResponseJson();
        if not Response.Contains('templateName') then
            exit;
        Response.Get('templateName', Token);
        if not Response.Contains('journalTemplateName') then
            Response.Add('journalTemplateName', Token.AsValue().AsText());
        Response.Get('batchName', Token);
        if not Response.Contains('journalBatchName') then
            Response.Add('journalBatchName', Token.AsValue().AsText());
        Argument.SetResponseJson(Response);
    end;

    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    begin
        Clear(Envelope);
        Envelope.ReadFrom('{"subject":{"use":"notUsed","forms":[],"description":"No subject is used; the template and the batch are sent in data."},"dataRequired":true,"version":"1.0","contentType":"text/json"}');
        exit(true);
    end;

    procedure GetTarget(var Target: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Target);
        Target.Add(ContractMgt.TargetEntry('data.journalTemplateName, data.journalBatchName, data.templateName, data.batchName', 'journal template and batch name', 'The item journal template and batch that hold the reclassification lines.'));
        exit(true);
    end;

    procedure GetParameters(var Parameters: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Parameters);
        Parameters.Add(ContractMgt.Parameter('journalTemplateName', 'string', false, 'Item journal template name, at most 10 characters; read as an upper-case code. Use a reclassification template (type Transfer); other template types are refused before posting. Required unless templateName is sent; journalTemplateName wins when both are sent.'));
        Parameters.Add(ContractMgt.Parameter('templateName', 'string', false, 'Alias of journalTemplateName, read only when journalTemplateName is absent.'));
        Parameters.Add(ContractMgt.Parameter('journalBatchName', 'string', false, 'Name of the journal batch to post, at most 10 characters; read as an upper-case code. Without lineSystemIds every line of the batch is posted. Required unless batchName is sent; journalBatchName wins when both are sent.'));
        Parameters.Add(ContractMgt.Parameter('batchName', 'string', false, 'Alias of journalBatchName, read only when journalBatchName is absent.'));
        Parameters.Add(ContractMgt.Parameter('lineSystemIds', 'array', false, 'Optional nonempty array of distinct SystemIds of lines in the identified batch; only those lines are posted. Without it every line of the batch is used.'));
        // Declared only when the deployed Foundation has the confirmation protocol; older Foundation advertises no confirmation.
        if Enum::"Bifrost Error Code ori".Names().Contains('ConfirmationRequired') then
            Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, CountUnit()));
        exit(true);
    end;

    procedure GetResponse(var Response: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Field: JsonObject;
        Children: JsonArray;
        Fields: JsonArray;
    begin
        Clear(Response);
        Response.Add('contentType', 'text/json');
        Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when the batch was posted.'));
        Fields.Add(ContractMgt.ResponseField('journalTemplateName', 'string', 'The template that was posted, as read from the request.'));
        Fields.Add(ContractMgt.ResponseField('journalBatchName', 'string', 'The batch that was posted, as read from the request.'));
        Fields.Add(ContractMgt.ResponseField('templateName', 'string', 'The journal template of the selected batch.'));
        Fields.Add(ContractMgt.ResponseField('batchName', 'string', 'The selected journal batch.'));
        Fields.Add(ContractMgt.ResponseField('postedLineCount', 'integer', 'Number of journal lines that were posted.'));
        Fields.Add(ContractMgt.ResponseField('itemRegisterNo', 'integer', 'Number of the item register that the posting created.'));
        Fields.Add(ContractMgt.ResponseField('fromEntryNo', 'integer', 'First item ledger entry number of the register.'));
        Fields.Add(ContractMgt.ResponseField('toEntryNo', 'integer', 'Last item ledger entry number of the register.'));
        Fields.Add(ContractMgt.ResponseField('fromPhysInventoryEntryNo', 'integer', 'First physical inventory ledger entry number of the register; 0 when the posting created none.'));
        Fields.Add(ContractMgt.ResponseField('toPhysInventoryEntryNo', 'integer', 'Last physical inventory ledger entry number of the register; 0 when the posting created none.'));
        Field := ContractMgt.ResponseField('result', 'array', 'The lines that were posted, as they were before posting.');
        Children.Add(ContractMgt.ResponseField('systemId', 'string', 'SystemId of the journal line.'));
        Children.Add(ContractMgt.ResponseField('lineNo', 'integer', 'Line number in the batch.'));
        Children.Add(ContractMgt.ResponseField('itemNo', 'string', 'Item number of the line.'));
        Children.Add(ContractMgt.ResponseField('quantity', 'decimal', 'The quantity of the line that was moved.'));
        Children.Add(ContractMgt.ResponseField('locationCode', 'string', 'Location code of the line.'));
        Children.Add(ContractMgt.ResponseField('newLocationCode', 'string', 'New location code of the line.'));
        Children.Add(ContractMgt.ResponseField('binCode', 'string', 'Bin code of the line.'));
        Children.Add(ContractMgt.ResponseField('newBinCode', 'string', 'New bin code of the line.'));
        Children.Add(ContractMgt.ResponseField('lotNo', 'string', 'Lot number; empty when the line has no single tracking assignment.'));
        Children.Add(ContractMgt.ResponseField('newLotNo', 'string', 'New lot number.'));
        Children.Add(ContractMgt.ResponseField('serialNo', 'string', 'Serial number; empty when the line has no single tracking assignment.'));
        Children.Add(ContractMgt.ResponseField('newSerialNo', 'string', 'New serial number.'));
        Children.Add(ContractMgt.ResponseField('packageNo', 'string', 'Package number; empty when the line has no single tracking assignment.'));
        Children.Add(ContractMgt.ResponseField('newPackageNo', 'string', 'New package number.'));
        Children.Add(ContractMgt.ResponseField('tracking', 'array', 'Every item tracking assignment of the line: lotNo, newLotNo, serialNo, newSerialNo, packageNo, newPackageNo and quantityBase.'));
        Field.Add('children', Children);
        Fields.Add(Field);
        Response.Add('fields', Fields);
        exit(true);
    end;

    procedure GetErrors(var Errors: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        ErrorHelp1Lbl: Label 'The journal template does not exist.', Comment = 'is-IS=Bókarsniðmátið er ekki til.';
        ErrorHelp2Lbl: Label 'Send the name of an existing Transfer journal template.', Comment = 'is-IS=Sendu heiti fyrirliggjandi bókarsniðmáts af gerðinni Transfer.';
        ErrorHelp3Lbl: Label 'The journal template is not of type Transfer.', Comment = 'is-IS=Bókarsniðmátið er ekki af gerðinni Transfer.';
        ErrorHelp4Lbl: Label 'Use a reclassification template; use the dedicated posting message for other journal types.', Comment = 'is-IS=Notaðu endurflokkunarsniðmát; notaðu viðeigandi bókunarskilaboð fyrir aðrar bókargerðir.';
        ErrorHelp5Lbl: Label 'journalTemplateName is absent.', Comment = 'is-IS=journalTemplateName vantar.';
        ErrorHelp6Lbl: Label 'Send journalTemplateName.', Comment = 'is-IS=Sendu journalTemplateName.';
        ErrorHelp7Lbl: Label 'journalBatchName is absent.', Comment = 'is-IS=journalBatchName vantar.';
        ErrorHelp8Lbl: Label 'Send journalBatchName.', Comment = 'is-IS=Sendu journalBatchName.';
        ErrorHelp9Lbl: Label 'The Reclassification domain is turned off for this company in Inventory Setup.', Comment = 'is-IS=Slökkt er á endurflokkun fyrir þetta fyrirtæki í birgðauppsetningu.';
        ErrorHelp10Lbl: Label 'Turn the domain on from the Inventory Setup page.', Comment = 'is-IS=Kveiktu á aðgerðasviðinu á birgðauppsetningarsíðunni.';
        ErrorHelp11Lbl: Label 'The caller lacks the posting permission set Inv. Posting Gate.', Comment = 'is-IS=Kallandi hefur ekki bókunarheimildasafnið Bókunarhlið birgða.';
        ErrorHelp12Lbl: Label 'Ask an administrator for Inv. Posting Gate.', Comment = 'is-IS=Biddu stjórnanda um Bókunarhlið birgða.';
        ErrorHelp13Lbl: Label 'The selected batch has no lines or native posting fails; native error text is preserved unchanged.', Comment = 'is-IS=Valin keyrsla hefur engar línur eða bókun mistekst; upprunaleg villuboð kerfisins haldast óbreytt.';
        ErrorHelp14Lbl: Label 'Check the selected batch and correct the posting error before retrying.', Comment = 'is-IS=Athugaðu valda bókarkeyrslu og leiðréttu bókunarvilluna áður en reynt er aftur.';
        ErrorHelp15Lbl: Label 'A journal selector is not JSON text.', Comment = 'is-IS=Bókarval er ekki JSON-texti.';
        ErrorHelp16Lbl: Label 'Send the documented selector as a JSON string.', Comment = 'is-IS=Sendu skjalfesta valbreytu sem JSON-streng.';
        ErrorHelp17Lbl: Label 'A journal selector exceeds 10 characters.', Comment = 'is-IS=Bókarval er lengra en 10 stafir.';
        ErrorHelp18Lbl: Label 'Use a journal template or batch name of at most 10 characters.', Comment = 'is-IS=Notaðu heiti bókarsniðmáts eða keyrslu með að hámarki 10 stöfum.';
    begin
        Clear(Errors);
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, ErrorHelp1Lbl, ErrorHelp2Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, ErrorHelp3Lbl, ErrorHelp4Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, ErrorHelp5Lbl, ErrorHelp6Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, ErrorHelp7Lbl, ErrorHelp8Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, ErrorHelp9Lbl, ErrorHelp10Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, ErrorHelp11Lbl, ErrorHelp12Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, ErrorHelp13Lbl, ErrorHelp14Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, ErrorHelp15Lbl, ErrorHelp16Lbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, ErrorHelp17Lbl, ErrorHelp18Lbl));
        exit(true);
    end;

    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Clear(Effect);
        Effect.Add('effect', 'irreversible');
        Effect.Add('changes', CountUnit() + ' Posts the selected lines of the item journal batch through the standard item journal batch posting: item ledger and value entries are created, an item register is written and the posted lines leave the journal. Posting is permanent when its transaction commits. It does not create or post a transfer order.');
        Effect.Add('idempotent', false);
        Effect.Add('permissionSet', 'BIFROST Full ori');
        Effect.Add('writes', true);
        Effect.Add('posts', true);
        exit(true);
    end;

    local procedure CountUnit(): Text
    var
        CountLbl: Label 'expectedCount counts one journal batch operation, always 1, regardless of the selected line or ledger entry count. It confirms the operation before batch validation. When Bifrost Setup requires confirmation, omit expectedCount to obtain the count without posting. Otherwise omission posts.', Locked = true;
    begin
        exit(CountLbl);
    end;

    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    procedure GetRelated(var Related: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Clear(Related);
        Related.Add(ContractMgt.RelatedEntry('Inventory.Reclassification.Check', 'Use it first to confirm that the template is a reclassification template.'));
        Related.Add(ContractMgt.RelatedEntry('Inventory.Reclassification.PreviewPost', 'Use it first to list the lines that the posting would process.'));
        exit(true);
    end;

    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Steps: JsonArray;
    begin
        Clear(Workflow);
        Steps.Add(ContractMgt.WorkflowStep('Inventory.Reclassification.Check', 'Confirm that the template is a reclassification template and see how many transfer lines the batch has.'));
        Steps.Add(ContractMgt.WorkflowStep('Inventory.Reclassification.PreviewPost', 'Simulate native posting and inspect the rolled-back ledger entries.'));
        Steps.Add(ContractMgt.WorkflowStep('Inventory.Reclassification.Post', 'Post the batch; the lines are written to the item ledger.'));
        Workflow.Add('steps', Steps);
        exit(true);
    end;

    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        ParameterExample1Lbl: Label 'Select journal lines by their own SystemIds in the selected batch', Comment = 'is-IS=Velja bókarlínur með eigin SystemId-auðkennum í valinni keyrslu';
    begin
        Clear(Examples);
        Examples.Add(ContractMgt.Example(
            'Post the reclassification batch DEFAULT',
            '{"type":"Inventory.Reclassification.Post","data":{"expectedCount":1,"journalTemplateName":"RECLASS","journalBatchName":"DEFAULT"}}',
            '{"status":"Success","templateName":"RECLASS","batchName":"DEFAULT","postedLineCount":1,"itemRegisterNo":1250,"fromEntryNo":8812,"toEntryNo":8813,"fromPhysInventoryEntryNo":0,"toPhysInventoryEntryNo":0,"result":[{"systemId":"6f1c1d2e-0000-0000-0000-000000000001","lineNo":10000,"itemNo":"1000","quantity":2,"locationCode":"BLUE","newLocationCode":"RED","binCode":"","newBinCode":"","lotNo":"","newLotNo":"","serialNo":"","newSerialNo":"","packageNo":"","newPackageNo":"","tracking":[]}],"journalTemplateName":"RECLASS","journalBatchName":"DEFAULT"}'));
        Examples.Add(ContractMgt.Example(ParameterExample1Lbl, '{"type":"Inventory.Reclassification.Post","data":{"expectedCount":1,"journalTemplateName":"RECLASS","journalBatchName":"DEFAULT","lineSystemIds":["11111111-1111-1111-1111-111111111111"]}}', '{"status":"Success","templateName":"RECLASS","batchName":"DEFAULT","postedLineCount":1,"itemRegisterNo":1250,"fromEntryNo":8812,"toEntryNo":8813,"fromPhysInventoryEntryNo":0,"toPhysInventoryEntryNo":0,"result":[{"systemId":"11111111-1111-1111-1111-111111111111","lineNo":10000,"itemNo":"1000","quantity":2,"locationCode":"BLUE","newLocationCode":"RED","binCode":"","newBinCode":"","lotNo":"","newLotNo":"","serialNo":"","newSerialNo":"","packageNo":"","newPackageNo":"","tracking":[]}],"journalTemplateName":"RECLASS","journalBatchName":"DEFAULT"}'));
        exit(true);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Posts the selected lines of a reclassification journal batch (all lines of the batch when lineSystemIds is absent) through the standard item journal batch posting. Posting is permanent and needs the Inv. Posting Gate permission set.';
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'Posting is permanent and commits with the message transaction. lineSystemIds selects a nonempty set of distinct lines belonging to the named batch; without it all lines of the batch are posted. It does not create or post a transfer order. ' +
            'The call requires an existing reclassification (Transfer) template before it reads or posts any journal line. Missing templates return RecordNotFound; other template types return PreconditionFailed with a nextStep. ' +
            'A missing or empty batch returns PreconditionFailed; a batch or selection that holds only the blank line left after posting counts as empty. After a timeout, check the item register before sending again. Native posting errors return PreconditionFailed with Business Central''s unchanged text and the selected batch; selected-line parameter refusals retain their specific code. Failed posting is rolled back. ' +
            'The caller needs the Inv. Posting Gate permission set (without it the call is not listed as enabled) and the table permissions that the standard item journal posting itself needs. The Reclassification domain must be turned on in Inventory Setup (a missing setup row counts as off). ' +
            'Use Inventory.Reclassification.Check first. Inventory.Reclassification.PreviewPost runs native posting preview, returns captured ledger entries and rolls back the simulated posting changes.';
        exit(true);
    end;
}
