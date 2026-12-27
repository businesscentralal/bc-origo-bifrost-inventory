namespace Origo.Bifrost.Inventory;

using Microsoft.Finance.GeneralLedger.Preview;
using Microsoft.Foundation.Navigate;
using Microsoft.Inventory.Costing;
using Microsoft.Inventory.Counting.Journal;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Posting;
using Microsoft.Inventory.Tracking;
using Origo.Bifrost;
using System.Utilities;

/// <summary>Native validation, filtered posting and rollback preview for dedicated inventory journals (physical inventory, reclassification and revaluation).</summary>
codeunit 10076840 "Inventory Native Journal ori"
{
    Access = Internal;

    var
        AllowedParameterLbl: Label 'A parameter listed in the message contract.', Comment = 'is-IS=Færibreyta sem er talin upp í samningi skilaboðanna.';
        TextExpectedLbl: Label 'Nonempty JSON text of at most %1 characters.', Comment = '%1 = maximum length; is-IS=JSON-texti sem er ekki tómur og er að hámarki %1 stafir.';
        EmptyBatchLbl: Label 'An empty physical inventory journal batch.', Comment = 'is-IS=Tóm talningarbókarkeyrsla.';
        RegisterExpectedLbl: Label 'A native item register for the selected journal.', Comment = 'is-IS=Innbyggð vöruskrá fyrir valda bók.';
        RequestNextStepLbl: Label 'Correct the named parameter or selected journal line using the expected value, then retry.', Comment = 'is-IS=Leiðréttu tilgreinda færibreytu eða valda bókarlínu samkvæmt væntu gildi og reyndu aftur.';
        MissingBatchErr: Label 'Journal batch %1 was not found.', Comment = '%1 = selected batch; is-IS=Bókarkeyrslan %1 fannst ekki.';
        MissingBatchNextLbl: Label 'Check the template and batch names or send the SystemId of an existing physical inventory batch.', Comment = 'is-IS=Athugaðu heiti sniðmáts og keyrslu eða sendu SystemId fyrirliggjandi birgðatalningarkeyrslu.';
        PhysicalTemplateErr: Label 'The selected batch must use a physical inventory journal template.', Comment = 'is-IS=Valin keyrsla verður að nota sniðmát fyrir talningarbók.';
        NonrecurringTemplateErr: Label 'The selected physical inventory journal template must not be recurring.', Comment = 'is-IS=Valið sniðmát fyrir talningarbók má ekki vera ítrekunarsniðmát.';
        PhysicalTemplateExpectedLbl: Label 'A nonrecurring physical inventory journal template.', Comment = 'is-IS=Sniðmát fyrir talningarbók sem er ekki ítrekunarsniðmát.';
        PhysicalTemplateNextStepLbl: Label 'Select an existing batch of a nonrecurring physical inventory journal template, then retry.', Comment = 'is-IS=Veldu fyrirliggjandi keyrslu með sniðmáti fyrir talningarbók sem er ekki ítrekunarsniðmát og reyndu aftur.';
        BatchErr: Label 'Identify one existing journal batch using templateName and batchName or subject TEMPLATE|BATCH or SystemId.', Comment = 'is-IS=Auðkenndu eina fyrirliggjandi bókarkeyrslu með templateName og batchName eða subject TEMPLATE|BATCH eða SystemId.';
        EmptyErr: Label 'The selected journal contains no lines.', Comment = 'is-IS=Valin bók inniheldur engar línur.';
        ParameterErr: Label 'Unsupported journal parameter %1.', Comment = '%1 = parameter name; is-IS=Bókafæribreytan %1 er ekki studd.';
        TextErr: Label 'Parameter %1 must be nonempty text of at most %2 characters.', Comment = '%1 = parameter name; %2 = maximum length; is-IS=Færibreytan %1 verður að vera texti sem er ekki tómur og er að hámarki %2 stafir.';
        SelectionErr: Label 'lineSystemIds must be a nonempty array of distinct SystemIds belonging to the identified journal batch.', Comment = 'is-IS=lineSystemIds verður að vera fylki sem er ekki tómt með aðgreindum SystemId sem tilheyra auðkenndri bókarkeyrslu.';
        NothingPostedErr: Label 'No native item register was produced.', Comment = 'is-IS=Engin innbyggð vöruskrá var mynduð.';
        NextStepLbl: Label 'Correct the selected journal lines before posting.', Comment = 'is-IS=Leiðréttu valdar bókarlínur áður en bókað er.';
        FutureDateLbl: Label 'Line %1 has a future posting date.', Comment = '%1 = line number; is-IS=Lína %1 hefur bókunardagsetningu í framtíðinni.';
        CycleNoPeriodErr: Label 'Item %1 has no counting period.', Comment = '%1 = item number; is-IS=Vara %1 hefur ekkert talningartímabil.';
        CycleNoPeriodLbl: Label 'An item or stockkeeping unit with a Phys. Invt. Counting Period code.', Comment = 'is-IS=Vara eða birgðageymslueining með kóða talningartímabils.';
        CycleNoPeriodNextLbl: Label 'Assign a counting period to the item (Item card, Physical Inventory) or remove it from the itemNo filter, then retry.', Comment = 'is-IS=Úthlutaðu talningartímabili á vöruna (vörukort, birgðatalning) eða fjarlægðu hana úr itemNo síunni og reyndu aftur.';
        CycleNoItemErr: Label 'No item matches the itemNo filter %1.', Comment = '%1 = item filter; is-IS=Engin vara samsvarar itemNo síunni %1.';
        CycleNoItemLbl: Label 'An existing item number or a filter that matches at least one item.', Comment = 'is-IS=Fyrirliggjandi vörunúmer eða sía sem samsvarar að minnsta kosti einni vöru.';
        CycleNoItemNextLbl: Label 'Check the itemNo filter or omit it to calculate every item that is due.', Comment = 'is-IS=Athugaðu itemNo síuna eða slepptu henni til að reikna allar vörur sem eru á tíma.';
        NonemptyErr: Label 'Calculate requires an empty physical inventory batch.', Comment = 'is-IS=Útreikningur krefst tómrar talningarbókarkeyrslu.';
        CountsErr: Label 'counts must contain distinct journal lines identified by lineNo or systemId; qtyCounted must be a nonnegative number when present.', Comment = 'is-IS=counts verður að innihalda aðgreindar bókarlínur auðkenndar með lineNo eða systemId; qtyCounted verður að vera tala sem er ekki neikvæð þegar hún er gefin upp.';
        NotTransferTemplateErr: Label 'Journal template %1 is not a reclassification (Transfer) template.', Comment = '%1 = template name; is-IS=Bókarsniðmátið %1 er ekki endurflokkunarsniðmát (Transfer).';
        LineParameterTok: Label 'line %1', Locked = true;
        EmptyExpectedLbl: Label 'at least one journal line', Comment = 'is-IS=a.m.k. ein bókarlína';
        RevalBatchErr: Label 'Identify a revaluation batch using subject TEMPLATE|BATCH, its SystemId or templateName and batchName.', Comment = 'is-IS=Auðkenndu endurmatskeyrslu með subject TEMPLATE|BATCH, SystemId eða templateName og batchName.';
        ReclassEmptyErr: Label 'Reclassification batch %1 %2 has no lines.', Comment = '%1 = template, %2 = batch, is-IS=Endurflokkunarkeyrsla %1 %2 hefur engar línur.';
        ReclassExpectedLbl: Label 'a nonempty Transfer journal batch that passes native posting', Comment = 'is-IS=millifærslubókarkeyrsla með línum sem stenst hefðbundna bókun';
        ReclassNextLbl: Label 'Check the selected batch and correct the posting error before retrying.', Comment = 'is-IS=Athugaðu valda bókarkeyrslu og leiðréttu bókunarvilluna áður en reynt er aftur.';
        RevalEmptyErr: Label 'The revaluation batch has no lines to post.', Comment = 'is-IS=Endurmatskeyrslan hefur engar línur til að bóka.';
        RevalParameterErr: Label 'Unsupported revaluation parameter %1.', Comment = '%1 = parameter name; is-IS=Endurmatsfæribreytan %1 er ekki studd.';
        RevalNextStepLbl: Label 'Review the revaluation journal lines before posting.', Comment = 'is-IS=Farðu yfir línur endurmatsbókarinnar áður en bókað er.';

    /// <summary>Answers a failed native journal invocation with its selected batch while retaining any more specific collected line context.</summary>
    procedure RespondWithFailure(var Argument: Record "Message Argument ori")
    var
        Parts: Codeunit "Inventory Contract Parts ori";
        Request: JsonObject;
        Received: Text;
        Expected: Text;
    begin
        Received := Argument.Subject;
        if Received = '' then begin
            Request := Argument.GetRequestJson();
            Request.WriteTo(Received);
        end;
        Expected := BatchErr;
        if Argument.Type in ["Message Type ori"::"Inventory.Revaluation.Post", "Message Type ori"::"Inventory.Revaluation.PreviewPost"] then
            Expected := RevalBatchErr;
        Parts.RespondWithNativeContext(Argument, 'journalBatch', Received, Expected, RequestNextStepLbl);
    end;

    /// <summary>Uses Foundation's published ItemJournal.Post interface to check its actual native table and posting permissions.</summary>
    procedure HasItemPostingPermission(): Boolean
    var
        ItemPost: Interface "Msg Interface ori";
    begin
        ItemPost := "Message Type ori"::"Inventory.ItemJournal.Post";
        exit(ItemPost.IsEnabled());
    end;

    /// <summary>Preserves Foundation's item-posting gate without accessing its internal gate objects or granting permissions.</summary>
    procedure AssertItemPostingPermission(var Argument: Record "Message Argument ori"): Boolean
    var
        DeniedLbl: Label 'Posting denied: native journal write permission and Item Posting Gate are required.', Comment = 'is-IS=Bókun hafnað: innbyggð ritheimild í bók og heimildasafnið „Bókunarhlið vara“ eru nauðsynleg.';
    begin
        if HasItemPostingPermission() then
            exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, DeniedLbl, '', '', 'Item Posting Gate', '');
        exit(false);
    end;

    /// <summary>Runs native line checks and returns readiness, errors and warnings without posting.</summary>
    procedure Check(var Argument: Record "Message Argument ori"; JournalType: Enum "Item Journal Template Type")
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        TempErrorMessage: Record "Error Message" temporary;
        ErrorContext: Codeunit "Error Context Element";
        ErrorManagement: Codeunit "Error Message Management";
        ErrorHandler: Codeunit "Error Message Handler";
        Response: JsonObject;
        Errors: JsonArray;
        Warnings: JsonArray;
        LineCount: Integer;
        Verdict: Text;
    begin
        CheckParameters(Argument, Argument.GetRequestJson(), '', false);
        if not ResolveSelection(Argument, JournalType, Batch, Line) then
            exit;
        if JournalType = JournalType::"Phys. Inventory" then
            ExcludeEmptyPhysicalLines(Line);
        LineCount := Line.Count();
        ErrorManagement.Activate(ErrorHandler);
        ErrorManagement.PushContext(ErrorContext, Database::"Item Journal Batch", 0, '');
        if Line.FindSet() then
            repeat
                ClearLastError();
                if not TryCheckLine(Line, JournalType) then
                    AddProblem(Errors, 'BusinessCentralError', GetLastErrorText(), StrSubstNo(LineParameterTok, Line."Line No."));
                if Line."Posting Date" > WorkDate() then
                    AddProblem(Warnings, 'InvalidLine', StrSubstNo(FutureDateLbl, Line."Line No."), StrSubstNo(LineParameterTok, Line."Line No."));
            until Line.Next() = 0
        else
            AddProblem(Errors, 'PreconditionFailed', EmptyErr, 'batchName');
        ErrorHandler.AppendTo(TempErrorMessage);
        if TempErrorMessage.FindSet() then
            repeat
                if TempErrorMessage."Message Type" = TempErrorMessage."Message Type"::Error then
                    AddProblem(Errors, 'BusinessCentralError', TempErrorMessage."Message", '')
                else
                    AddProblem(Warnings, 'BusinessCentralError', TempErrorMessage."Message", '');
            until TempErrorMessage.Next() = 0;
        Verdict := 'Ready';
        if Warnings.Count() > 0 then
            Verdict := 'ReadyWithWarnings';
        if Errors.Count() > 0 then
            Verdict := 'NotReady';
        AddBatch(Response, Batch);
        Response.Add('validationResult', Verdict);
        Response.Add('lineCount', LineCount);
        Response.Add('errorCount', Errors.Count());
        Response.Add('warningCount', Warnings.Count());
        Response.Add('errors', Errors);
        Response.Add('warnings', Warnings);
        SetResponse(Argument, Response);
    end;

    /// <summary>Posts the selected native lines with inner commits suppressed; called inside Codeunit.Run isolation.</summary>
    procedure Post(var Argument: Record "Message Argument ori"; JournalType: Enum "Item Journal Template Type")
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Register: Record "Item Register";
        PostBatch: Codeunit "Item Jnl.-Post Batch";
        Response: JsonObject;
        Results: JsonArray;
    begin
        Line.LockTable();
        CheckParameters(Argument, Argument.GetRequestJson(), '', true);
        if not ResolveSelection(Argument, JournalType, Batch, Line) then
            exit;
        if JournalType = JournalType::"Phys. Inventory" then
            ExcludeEmptyPhysicalLines(Line);
        if Line.IsEmpty() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, EmptyErr, 'journalBatchName', Batch.Name, EmptyExpectedLbl, NextStepLbl);
            exit;
        end;
        if RefuseLeftoverSelection(Argument, JournalType, Batch, Line) then
            exit;
        ReadLines(Argument, Line, JournalType, Results);
        PostBatch.SetSuppressCommit(true);
        PostBatch.Run(Line);
        if (Line."Line No." = 0) or not Register.Get(Line."Line No.") then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::BusinessCentralError, NothingPostedErr, 'batchName', Batch.Name, RegisterExpectedLbl);
        AddBatch(Response, Batch);
        Response.Add('postedLineCount', Results.Count());
        Response.Add('itemRegisterNo', Register."No.");
        Response.Add('fromEntryNo', Register."From Entry No.");
        Response.Add('toEntryNo', Register."To Entry No.");
        Response.Add('fromPhysInventoryEntryNo', Register."From Phys. Inventory Entry No.");
        Response.Add('toPhysInventoryEntryNo', Register."To Phys. Inventory Entry No.");
        Response.Add('result', Results);
        SetResponse(Argument, Response);
    end;

    /// <summary>Uses native posting preview and the public Foundation serializer for captured rollback entries.</summary>
    procedure Preview(var Argument: Record "Message Argument ori"; JournalType: Enum "Item Journal Template Type")
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        TempDocumentEntry: Record "Document Entry" temporary;
        NativePreview: Codeunit "Gen. Jnl.-Post Preview";
        ItemPost: Codeunit "Item Jnl.-Post";
        Handler: Codeunit "Posting Preview Event Handler";
        PreviewHelper: Codeunit "Posting Preview Helper ori";
        Fields: List of [Text];
        PreviewEntries: JsonArray;
        Results: JsonArray;
        Totals: JsonObject;
        Response: JsonObject;
        EntryCount: Integer;
        GLEntryCount: Integer;
        Balanced: Boolean;
    begin
        CheckParameters(Argument, Argument.GetRequestJson(), '', false);
        if not ResolveSelection(Argument, JournalType, Batch, Line) then
            exit;
        if JournalType = JournalType::"Phys. Inventory" then
            ExcludeEmptyPhysicalLines(Line);
        if Line.IsEmpty() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, EmptyErr, 'journalBatchName', Batch.Name, EmptyExpectedLbl, NextStepLbl);
            exit;
        end;
        if RefuseLeftoverSelection(Argument, JournalType, Batch, Line) then
            exit;
        ReadLines(Argument, Line, JournalType, Results);
        BindSubscription(ItemPost);
        NativePreview.SetContext(ItemPost, Line);
        if NativePreview.Run() then;
        UnbindSubscription(ItemPost);
        if not NativePreview.IsSuccess() then begin
            PreviewHelper.RespondWithPreviewError(Argument, GetLastErrorText(), NextStepLbl);
            exit;
        end;
        NativePreview.GetPreviewHandler(Handler);
        PreviewHelper.GetPreviewFieldNames(Fields);
        Handler.FillDocumentEntry(TempDocumentEntry);
        if TempDocumentEntry.FindSet() then
            repeat
                PreviewHelper.AddTableToPreview(PreviewEntries, Handler, TempDocumentEntry."Table ID", TempDocumentEntry."Table Name", Fields);
            until TempDocumentEntry.Next() = 0;
        if not PreviewHelper.EvaluatePreviewOutcome(Argument, PreviewEntries, Handler, NextStepLbl, Totals, Balanced, EntryCount, GLEntryCount) then
            exit;
        AddBatch(Response, Batch);
        Response.Add('linesToPost', Results.Count());
        Response.Add('rollback', true);
        Response.Add('preview', PreviewEntries);
        Response.Add('totals', Totals);
        Response.Add('result', Results);
        PreviewHelper.AddEntryCounts(Response, EntryCount, GLEntryCount);
        SetResponse(Argument, Response);
    end;

    /// <summary>Runs native report 790 into one explicitly selected empty physical-inventory batch.</summary>
    procedure Calculate(var Argument: Record "Message Argument ori")
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Item: Record Item;
        CalculateInventory: Report "Calculate Inventory";
        Reader: Codeunit "Request Value Reader ori";
        Request: JsonObject;
        Response: JsonObject;
        PostingDate: Date;
        DocumentNo: Code[20];
        IncludeZero: Boolean;
        IncludeNoTransactions: Boolean;
        BatchState: Integer;
        MissingRight: Text;
    begin
        Request := Argument.GetRequestJson();
        CheckParameters(Argument, Request, 'Calculate', false);
        Line.LockTable();
        if not Resolve(Argument, "Item Journal Template Type"::"Phys. Inventory", Batch, Line) then
            exit;
        BatchState := ClassifyPlaceholderBatch(Line, MissingRight);
        if BatchState = 2 then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::PreconditionFailed, NonemptyErr, 'batchName', Batch.Name, EmptyBatchLbl);
        if BatchState = 3 then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::PermissionDenied, MissingRight, 'batchName', Batch.Name, EmptyBatchLbl);
        if not Reader.TryReadDate(Argument, Request, 'postingDate', true, PostingDate) then
            exit;
        DocumentNo := CopyStr(ReadText(Request, 'documentNo', Argument, 20), 1, 20);
        if not Reader.TryReadBoolean(Argument, Request, 'itemsNotOnInventory', Request.Contains('itemsNotOnInventory'), IncludeZero) then
            exit;
        if not Reader.TryReadBoolean(Argument, Request, 'includeItemsWithNoTransactions', Request.Contains('includeItemsWithNoTransactions'), IncludeNoTransactions) then
            exit;
        if Request.Contains('itemNo') then
            Item.SetFilter("No.", ReadText(Request, 'itemNo', Argument, 2048));
        if Request.Contains('locationCode') then
            Item.SetFilter("Location Filter", ReadText(Request, 'locationCode', Argument, 2048));
        if Request.Contains('variantCode') then
            Item.SetFilter("Variant Filter", ReadText(Request, 'variantCode', Argument, 2048));
        if BatchState = 1 then
            DeletePlaceholderLines(Line);
        Line."Journal Template Name" := Batch."Journal Template Name";
        Line."Journal Batch Name" := Batch.Name;
        CalculateInventory.SetItemJnlLine(Line);
        CalculateInventory.InitializeRequest(PostingDate, DocumentNo, IncludeZero, IncludeNoTransactions);
        CalculateInventory.SetHideValidationDialog(true);
        CalculateInventory.SetTableView(Item);
        CalculateInventory.UseRequestPage(false);
        CalculateInventory.Run();
        AddBatch(Response, Batch);
        Response.Add('linesCreated', Line.Count());
        Response.Add('posted', false);
        SetResponse(Argument, Response);
    end;

    /// <summary>Calculates a cycle counting journal: the items and stockkeeping units that are due by their counting period are filled into one empty physical-inventory batch with native report 790, then their counting dates are advanced natively.</summary>
    procedure CalculateCycleCount(var Argument: Record "Message Argument ori")
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Item: Record Item;
        Sku: Record "Stockkeeping Unit";
        Reader: Codeunit "Request Value Reader ori";
        Request: JsonObject;
        Response: JsonObject;
        PostingDate: Date;
        DocumentNo: Code[20];
        IncludeZero: Boolean;
        ItemFilter: Text;
        LocationFilter: Text;
        VariantFilter: Text;
        Counted: Integer;
        BatchState: Integer;
        MissingRight: Text;
    begin
        Request := Argument.GetRequestJson();
        CheckParameters(Argument, Request, 'CycleCount', false);
        Line.LockTable();
        if not Resolve(Argument, "Item Journal Template Type"::"Phys. Inventory", Batch, Line) then
            exit;
        BatchState := ClassifyPlaceholderBatch(Line, MissingRight);
        if BatchState = 2 then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::PreconditionFailed, NonemptyErr, 'batchName', Batch.Name, EmptyBatchLbl);
        if BatchState = 3 then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::PermissionDenied, MissingRight, 'batchName', Batch.Name, EmptyBatchLbl);
        if not Reader.TryReadDate(Argument, Request, 'postingDate', true, PostingDate) then
            exit;
        DocumentNo := CopyStr(ReadText(Request, 'documentNo', Argument, 20), 1, 20);
        if not Reader.TryReadBoolean(Argument, Request, 'itemsNotOnInventory', Request.Contains('itemsNotOnInventory'), IncludeZero) then
            exit;
        if Request.Contains('itemNo') then
            ItemFilter := ReadText(Request, 'itemNo', Argument, 2048);
        if Request.Contains('locationCode') then
            LocationFilter := ReadText(Request, 'locationCode', Argument, 2048);
        if Request.Contains('variantCode') then
            VariantFilter := ReadText(Request, 'variantCode', Argument, 2048);
        if ItemFilter <> '' then begin
            Item.SetFilter("No.", ItemFilter);
            if Item.IsEmpty() then
                RaiseCycleRefusal(Argument, "Bifrost Error Code ori"::RecordNotFound, StrSubstNo(CycleNoItemErr, ItemFilter), 'itemNo', ItemFilter, CycleNoItemLbl, CycleNoItemNextLbl);
            if Item.FindSet() then
                repeat
                    if not HasCountingPeriod(Item) then
                        RaiseCycleRefusal(Argument, "Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(CycleNoPeriodErr, Item."No."), 'itemNo', Item."No.", CycleNoPeriodLbl, CycleNoPeriodNextLbl);
                until Item.Next() = 0;
        end;
        if BatchState = 1 then
            DeletePlaceholderLines(Line);
        Clear(Item);
        if ItemFilter <> '' then
            Item.SetFilter("No.", ItemFilter);
        Item.SetFilter("Phys Invt Counting Period Code", '<>%1', '');
        Item.SetFilter("Next Counting Start Date", '<>%1&<=%2', 0D, PostingDate);
        if Item.FindSet() then
            repeat
                CalculateCountedItem(Line, Batch, Item."No.", LocationFilter, VariantFilter, PostingDate, DocumentNo, IncludeZero, Item."Phys Invt Counting Period Code");
                UpdateItemCountingDates(Item."No.");
                Counted += 1;
            until Item.Next() = 0;
        if ItemFilter <> '' then
            Sku.SetFilter("Item No.", ItemFilter);
        if LocationFilter <> '' then
            Sku.SetFilter("Location Code", LocationFilter);
        if VariantFilter <> '' then
            Sku.SetFilter("Variant Code", VariantFilter);
        Sku.SetFilter("Phys Invt Counting Period Code", '<>%1', '');
        Sku.SetFilter("Next Counting Start Date", '<>%1&<=%2', 0D, PostingDate);
        if Sku.FindSet() then
            repeat
                CalculateCountedSku(Line, Batch, Sku, PostingDate, DocumentNo, IncludeZero);
                UpdateSkuCountingDates(Sku."Item No.", Sku."Location Code", Sku."Variant Code");
                Counted += 1;
            until Sku.Next() = 0;
        Clear(Line);
        Line.SetRange("Journal Template Name", Batch."Journal Template Name");
        Line.SetRange("Journal Batch Name", Batch.Name);
        AddBatch(Response, Batch);
        Response.Add('itemsCalculated', Counted);
        Response.Add('linesCreated', Line.Count());
        Response.Add('posted', false);
        SetResponse(Argument, Response);
    end;

    local procedure HasCountingPeriod(Item: Record Item): Boolean
    begin
        exit((Item."Phys Invt Counting Period Code" <> '') or HasSkuPeriod(Item."No."));
    end;

    local procedure HasSkuPeriod(ItemNo: Code[20]): Boolean
    var
        Sku: Record "Stockkeeping Unit";
    begin
        Sku.SetRange("Item No.", ItemNo);
        Sku.SetFilter("Phys Invt Counting Period Code", '<>%1', '');
        exit(not Sku.IsEmpty());
    end;

    /// <summary>Item counting period: report 790 in item cycle mode skips every stock combination that has its own stockkeeping unit, as the native cycle count does.</summary>
    local procedure CalculateCountedItem(var Line: Record "Item Journal Line"; Batch: Record "Item Journal Batch"; ItemNo: Code[20]; LocationFilter: Text; VariantFilter: Text; PostingDate: Date; DocumentNo: Code[20]; IncludeZero: Boolean; PeriodCode: Code[10])
    var
        Item: Record Item;
        CycleSourceType: Option " ",Item,SKU;
    begin
        Item.SetRange("No.", ItemNo);
        if LocationFilter <> '' then
            Item.SetFilter("Location Filter", LocationFilter);
        if VariantFilter <> '' then
            Item.SetFilter("Variant Filter", VariantFilter);
        RunCalculateInventory(Line, Batch, Item, PostingDate, DocumentNo, IncludeZero, PeriodCode, CycleSourceType::Item);
    end;

    /// <summary>Stockkeeping unit counting period: exactly the unit's location and variant, blank values included.</summary>
    local procedure CalculateCountedSku(var Line: Record "Item Journal Line"; Batch: Record "Item Journal Batch"; Sku: Record "Stockkeeping Unit"; PostingDate: Date; DocumentNo: Code[20]; IncludeZero: Boolean)
    var
        Item: Record Item;
        CycleSourceType: Option " ",Item,SKU;
    begin
        Item.SetRange("No.", Sku."Item No.");
        Item.SetRange("Location Filter", Sku."Location Code");
        Item.SetRange("Variant Filter", Sku."Variant Code");
        RunCalculateInventory(Line, Batch, Item, PostingDate, DocumentNo, IncludeZero, Sku."Phys Invt Counting Period Code", CycleSourceType::SKU);
    end;

    local procedure RunCalculateInventory(var Line: Record "Item Journal Line"; Batch: Record "Item Journal Batch"; var Item: Record Item; PostingDate: Date; DocumentNo: Code[20]; IncludeZero: Boolean; PeriodCode: Code[10]; CycleSourceType: Option " ",Item,SKU)
    var
        CalculateInventory: Report "Calculate Inventory";
    begin
        Clear(Line);
        Line."Journal Template Name" := Batch."Journal Template Name";
        Line."Journal Batch Name" := Batch.Name;
        CalculateInventory.SetItemJnlLine(Line);
        CalculateInventory.InitializeRequest(PostingDate, DocumentNo, IncludeZero, false);
        CalculateInventory.InitializePhysInvtCount(PeriodCode, CycleSourceType);
        CalculateInventory.SetHideValidationDialog(true);
        CalculateInventory.SetTableView(Item);
        CalculateInventory.UseRequestPage(false);
        CalculateInventory.Run();
    end;

    local procedure UpdateItemCountingDates(ItemNo: Code[20])
    var
        Item: Record Item;
        CountManagement: Codeunit "Phys. Invt. Count.-Management";
    begin
        Item.Get(ItemNo);
        CountManagement.SetHideValidationDialog(true);
        CountManagement.UpdateItemPhysInvtCount(Item);
    end;

    local procedure UpdateSkuCountingDates(ItemNo: Code[20]; LocationCode: Code[10]; VariantCode: Code[10])
    var
        Sku: Record "Stockkeeping Unit";
        CountManagement: Codeunit "Phys. Invt. Count.-Management";
    begin
        Sku.Get(LocationCode, ItemNo, VariantCode);
        CountManagement.SetHideValidationDialog(true);
        CountManagement.UpdateSKUPhysInvtCount(Sku);
    end;

    local procedure RaiseCycleRefusal(var Argument: Record "Message Argument ori"; Code: Enum "Bifrost Error Code ori"; MessageText: Text; Parameter: Text; Received: Text; Expected: Text; NextStep: Text)
    begin
        Argument.AddError(Code, MessageText, Parameter, Received, Expected, NextStep);
        Argument.RaiseCollectedErrors(Code, MessageText);
    end;

    /// <summary>Validates each supplied count atomically; omitted quantity leaves that line unchanged, explicit zero is written.</summary>
    procedure RecordCount(var Argument: Record "Message Argument ori")
    var
        Batch: Record "Item Journal Batch";
        Lines: Record "Item Journal Line";
        Line: Record "Item Journal Line";
        Request: JsonObject;
        Count: JsonObject;
        Result: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        Entry: JsonToken;
        Counts: JsonArray;
        Results: JsonArray;
        LineIds: List of [Guid];
        LineId: Guid;
        LineNo: Integer;
        BeforeQuantity: Decimal;
        CountedQuantity: Decimal;
        ParameterName: Text;
        CountIndex: Integer;
    begin
        Request := Argument.GetRequestJson();
        NormalizeLegacyCount(Argument, Request);
        CheckParameters(Argument, Request, 'RecordCount', false);
        Lines.LockTable();
        if not Resolve(Argument, "Item Journal Template Type"::"Phys. Inventory", Batch, Lines) then
            exit;
        if not Request.Get('counts', Token) or not Token.IsArray() then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, CountsErr, 'counts', RequestValue(Argument.GetRequestJson(), 'counts'), CountsErr);
        Counts := Token.AsArray();
        if Counts.Count() = 0 then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, CountsErr, 'counts', RequestValue(Argument.GetRequestJson(), 'counts'), CountsErr);
        // Validate every entry before any Modify; later native errors still roll back through the process codeunit.
        foreach Entry in Counts do begin
            CountIndex += 1;
            if not Entry.IsObject() then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, CountsErr, 'counts', RequestValue(Argument.GetRequestJson(), 'counts'), CountsErr);
            Count := Entry.AsObject();
            foreach ParameterName in Count.Keys() do
                if not (ParameterName in ['lineNo', 'systemId', 'qtyCounted']) then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, StrSubstNo(ParameterErr, ParameterName), ParameterName, RequestValue(Count, ParameterName), AllowedParameterLbl);
            Clear(LineId);
            if Count.Contains('systemId') then begin
                if not Evaluate(LineId, ReadText(Count, 'systemId', Argument, 50)) or IsNullGuid(LineId) then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, CountsErr, 'counts', RequestValue(Argument.GetRequestJson(), 'counts'), CountsErr);
                if not Line.GetBySystemId(LineId) then begin
                    RefuseMissingCount(Argument, Count, CountIndex);
                    exit;
                end;
            end else begin
                LineNo := ReadLineNo(Argument, Count);
                if not Line.Get(Batch."Journal Template Name", Batch.Name, LineNo) then begin
                    RefuseMissingCount(Argument, Count, CountIndex);
                    exit;
                end;
                LineId := Line.SystemId;
            end;
            if (Line."Journal Template Name" <> Batch."Journal Template Name") or (Line."Journal Batch Name" <> Batch.Name) then begin
                RefuseMissingCount(Argument, Count, CountIndex);
                exit;
            end;
            if Count.Contains('lineNo') then begin
                LineNo := ReadLineNo(Argument, Count);
                if LineNo <> Line."Line No." then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, CountsErr, 'counts', RequestValue(Argument.GetRequestJson(), 'counts'), CountsErr);
            end;
            if LineIds.Contains(LineId) then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, CountsErr, 'counts', RequestValue(Argument.GetRequestJson(), 'counts'), CountsErr);
            LineIds.Add(LineId);
            CheckLineType(Line, "Item Journal Template Type"::"Phys. Inventory");
            if Count.Contains('qtyCounted') then begin
                CountedQuantity := ReadCount(Argument, Count);
                if CountedQuantity < 0 then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, CountsErr, 'counts', RequestValue(Argument.GetRequestJson(), 'counts'), CountsErr);
            end;
        end;
        LineNo := 0;
        foreach Entry in Counts do begin
            LineNo += 1;
            Line.GetBySystemId(LineIds.Get(LineNo));
            Count := Entry.AsObject();
            BeforeQuantity := Line."Qty. (Phys. Inventory)";
            if Count.Contains('qtyCounted') then begin
                CountedQuantity := ReadCount(Argument, Count);
                Line.Validate("Qty. (Phys. Inventory)", CountedQuantity);
                Line.Modify(true);
            end;
            Clear(Result);
            Result.Add('systemId', Format(Line.SystemId, 0, 4));
            Result.Add('lineNo', Line."Line No.");
            Result.Add('counted', Count.Contains('qtyCounted'));
            Result.Add('before', BeforeQuantity);
            Result.Add('after', Line."Qty. (Phys. Inventory)");
            Result.Add('quantityCalculated', Line."Qty. (Calculated)");
            Result.Add('adjustmentQuantity', Line.Quantity);
            Results.Add(Result);
        end;
        AddBatch(Response, Batch);
        Response.Add('result', Results);
        if Argument.Type = "Message Type ori"::"Inventory.PhysInventory.Record" then begin
            Response.Add('lineNo', Line."Line No.");
            Response.Add('quantity', Line."Qty. (Phys. Inventory)");
            Response.Add('quantityCalculated', Line."Qty. (Calculated)");
        end;
        SetResponse(Argument, Response);
    end;

    local procedure NormalizeLegacyCount(Argument: Record "Message Argument ori"; var Request: JsonObject)
    var
        Count: JsonObject;
        Counts: JsonArray;
        Token: JsonToken;
    begin
        if Argument.Type <> "Message Type ori"::"Inventory.PhysInventory.Record" then
            exit;
        if Request.Contains('counts') then
            exit;
        if Request.Get('lineNo', Token) then begin
            Count.Add('lineNo', Token);
            Request.Remove('lineNo');
        end;
        if Request.Get('quantity', Token) then begin
            Count.Add('qtyCounted', Token);
            Request.Remove('quantity');
        end;
        Counts.Add(Count);
        Request.Add('counts', Counts);
    end;

    local procedure ReadCount(var Argument: Record "Message Argument ori"; Count: JsonObject): Decimal
    var
        Token: JsonToken;
        Serialized: Text;
        Number: Decimal;
    begin
        if not Count.Get('qtyCounted', Token) or not Token.IsValue() then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, CountsErr, 'qtyCounted', RequestValue(Count, 'qtyCounted'), CountsErr);
        Token.WriteTo(Serialized);
        if not Evaluate(Number, Serialized, 9) or (Number < 0) then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, CountsErr, 'qtyCounted', RequestValue(Count, 'qtyCounted'), CountsErr);
        exit(Number);
    end;

    local procedure ReadLineNo(var Argument: Record "Message Argument ori"; Count: JsonObject): Integer
    var
        Token: JsonToken;
        Serialized: Text;
        Number: Decimal;
    begin
        if not Count.Get('lineNo', Token) or not Token.IsValue() then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, CountsErr, 'lineNo', RequestValue(Count, 'lineNo'), CountsErr);
        Token.WriteTo(Serialized);
        if not Evaluate(Number, Serialized, 9) then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, CountsErr, 'lineNo', RequestValue(Count, 'lineNo'), CountsErr);
        if (Number <= 0) or (Number > 2147483647) or (Number <> Round(Number, 1)) then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, CountsErr, 'lineNo', RequestValue(Count, 'lineNo'), CountsErr);
        exit(Number);
    end;

    local procedure CheckParameters(var Argument: Record "Message Argument ori"; Request: JsonObject; Operation: Text; AllowConfirmation: Boolean)
    var
        ParameterName: Text;
    begin
        foreach ParameterName in Request.Keys() do
            if not ((ParameterName in ['templateName', 'batchName', 'journalTemplateName', 'journalBatchName']) or
                    (AllowConfirmation and (ParameterName = 'expectedCount'))) then
                case Operation of
                    'Calculate':
                        if not (ParameterName in ['postingDate', 'documentNo', 'itemNo', 'locationCode', 'variantCode', 'itemsNotOnInventory', 'includeItemsWithNoTransactions']) then
                            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, StrSubstNo(ParameterErr, ParameterName), ParameterName, RequestValue(Request, ParameterName), AllowedParameterLbl);
                    'CycleCount':
                        if not (ParameterName in ['postingDate', 'documentNo', 'itemNo', 'locationCode', 'variantCode', 'itemsNotOnInventory']) then
                            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, StrSubstNo(ParameterErr, ParameterName), ParameterName, RequestValue(Request, ParameterName), AllowedParameterLbl);
                    'RecordCount':
                        if ParameterName <> 'counts' then
                            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, StrSubstNo(ParameterErr, ParameterName), ParameterName, RequestValue(Request, ParameterName), AllowedParameterLbl);
                    else
                        if ParameterName <> 'lineSystemIds' then
                            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, StrSubstNo(ParameterErr, ParameterName), ParameterName, RequestValue(Request, ParameterName), AllowedParameterLbl);
                end;
    end;

    local procedure Resolve(var Argument: Record "Message Argument ori"; JournalType: Enum "Item Journal Template Type"; var Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line"): Boolean
    var
        JournalTemplate: Record "Item Journal Template";
        Request: JsonObject;
        TemplateName: Code[10];
        BatchName: Code[10];
        BatchId: Guid;
        Parts: List of [Text];
    begin
        if not (JournalType in [JournalType::"Phys. Inventory", JournalType::Transfer]) then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, BatchErr, 'batchName', Argument.Subject, BatchErr);
        Request := Argument.GetRequestJson();
        if JournalType = JournalType::Transfer then
            if Argument.Type = "Message Type ori"::"Inventory.Reclassification.Check" then begin
                if Request.Contains('templateName') then
                    Request.Remove('journalTemplateName');
                if Request.Contains('batchName') then
                    Request.Remove('journalBatchName');
            end else begin
                if Request.Contains('journalTemplateName') then
                    Request.Remove('templateName');
                if Request.Contains('journalBatchName') then
                    Request.Remove('batchName');
            end;
        NormalizeAlias(Argument, Request, 'journalTemplateName', 'templateName');
        NormalizeAlias(Argument, Request, 'journalBatchName', 'batchName');
        if Request.Contains('templateName') or Request.Contains('batchName') then begin
            TemplateName := CopyStr(ReadText(Request, 'templateName', Argument, 10), 1, 10);
            BatchName := CopyStr(ReadText(Request, 'batchName', Argument, 10), 1, 10);
        end;
        if Argument.Subject <> '' then
            if not Evaluate(BatchId, Argument.Subject) then begin
                Parts := Argument.Subject.Split('|');
                if Parts.Count() <> 2 then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, BatchErr, 'batchName', Argument.Subject, BatchErr);
                if (Parts.Get(1) = '') or (Parts.Get(2) = '') or (StrLen(Parts.Get(1)) > 10) or (StrLen(Parts.Get(2)) > 10) then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, BatchErr, 'batchName', Argument.Subject, BatchErr);
                if (TemplateName <> '') and ((TemplateName <> UpperCase(Parts.Get(1))) or (BatchName <> UpperCase(Parts.Get(2)))) then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, BatchErr, 'batchName', Argument.Subject, BatchErr);
                TemplateName := CopyStr(Parts.Get(1), 1, 10);
                BatchName := CopyStr(Parts.Get(2), 1, 10);
            end else
                if IsNullGuid(BatchId) then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, BatchErr, 'batchName', Argument.Subject, BatchErr);
        if IsNullGuid(BatchId) and ((TemplateName = '') or (BatchName = '')) then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, BatchErr, 'batchName', Argument.Subject, BatchErr);
        if not IsNullGuid(BatchId) then begin
            if not Batch.GetBySystemId(BatchId) then
                exit(RefuseMissingBatch(Argument, TemplateName, BatchName));
            if (TemplateName <> '') and ((TemplateName <> Batch."Journal Template Name") or (BatchName <> Batch.Name)) then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, BatchErr, 'batchName', Argument.Subject, BatchErr);
        end else
            if not Batch.Get(TemplateName, BatchName) then
                exit(RefuseMissingBatch(Argument, TemplateName, BatchName));
        if not JournalTemplate.Get(Batch."Journal Template Name") then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::RecordNotFound, BatchErr, 'templateName', Batch."Journal Template Name", PhysicalTemplateExpectedLbl);
        if (JournalType = JournalType::Transfer) and (JournalTemplate.Type <> JournalType) then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NotTransferTemplateErr, JournalTemplate.Name), TemplateParameterName(Request), JournalTemplate.Name, 'Transfer');
        if JournalTemplate.Type <> JournalType then
            RaiseTemplateRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, PhysicalTemplateErr, JournalTemplate.Name);
        if JournalTemplate.Recurring then
            RaiseTemplateRefusal(Argument, "Bifrost Error Code ori"::PreconditionFailed, NonrecurringTemplateErr, JournalTemplate.Name);
        Line.SetRange("Journal Template Name", Batch."Journal Template Name");
        Line.SetRange("Journal Batch Name", Batch.Name);
        exit(true);
    end;

    local procedure RefuseMissingBatch(var Argument: Record "Message Argument ori"; TemplateName: Text; BatchName: Text): Boolean
    var
        ParameterName: Text;
        Identifier: Text;
        ExpectedLbl: Label 'an existing physical inventory journal batch', Comment = 'is-IS=fyrirliggjandi birgðatalningarbókarkeyrsla';
    begin
        ParameterName := 'batchName';
        Identifier := TemplateName + '|' + BatchName;
        if Argument.Subject <> '' then begin
            ParameterName := 'subject';
            Identifier := Argument.Subject;
        end;
        Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(MissingBatchErr, Identifier), ParameterName, Identifier, ExpectedLbl, MissingBatchNextLbl);
        exit(false);
    end;

    local procedure RefuseMissingCount(var Argument: Record "Message Argument ori"; Count: JsonObject; CountIndex: Integer)
    var
        ParameterName: Text;
        Received: Text;
        MissingLineErr: Label 'The count line was not found in the selected journal batch.', Comment = 'is-IS=Talningarlínan fannst ekki í valinni bókarkeyrslu.';
        ExpectedLbl: Label 'a line belonging to the selected batch', Comment = 'is-IS=lína sem tilheyrir valinni keyrslu';
        NextLbl: Label 'Use a lineNo or systemId from the selected physical inventory batch.', Comment = 'is-IS=Notaðu lineNo eða systemId úr valinni birgðatalningarkeyrslu.';
    begin
        ParameterName := 'lineNo';
        if Count.Contains('systemId') then begin
            ParameterName := 'systemId';
            Received := ReadText(Count, 'systemId', Argument, 50);
        end else
            Received := Format(ReadLineNo(Argument, Count), 0, 9);
        ParameterName := 'counts[' + Format(CountIndex, 0, 9) + '].' + ParameterName;
        Argument.RespondWithError("Bifrost Error Code ori"::InvalidLine, MissingLineErr, ParameterName, Received, ExpectedLbl, NextLbl);
    end;

    local procedure ResolveSelection(var Argument: Record "Message Argument ori"; JournalType: Enum "Item Journal Template Type"; var Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line"): Boolean
    begin
        // Only Check, Post and Preview accept lineSystemIds; Calculate and RecordCount reject it in CheckParameters.
        if not Resolve(Argument, JournalType, Batch, Line) then
            exit(false);
        SelectLines(Argument, Argument.GetRequestJson(), Batch, Line);
        exit(true);
    end;

    local procedure TemplateParameterName(Request: JsonObject): Text
    begin
        if Request.Contains('journalTemplateName') then
            exit('journalTemplateName');
        exit('templateName');
    end;

    local procedure NormalizeAlias(var Argument: Record "Message Argument ori"; var Request: JsonObject; AliasName: Text; Name: Text)
    var
        Value: Text;
    begin
        if Request.Contains(AliasName) then begin
            Value := ReadText(Request, AliasName, Argument, 10);
            if Request.Contains(Name) then begin
                if UpperCase(ReadText(Request, Name, Argument, 10)) <> UpperCase(Value) then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, BatchErr, 'batchName', Argument.Subject, BatchErr);
            end else
                Request.Add(Name, Value);
            Request.Remove(AliasName);
        end;
        if Request.Contains(Name) then
            ReadText(Request, Name, Argument, 10);
    end;

    local procedure ReadText(Request: JsonObject; Name: Text; var Argument: Record "Message Argument ori"; Maximum: Integer): Text
    var
        Token: JsonToken;
        Serialized: Text;
        Value: Text;
    begin
        if not Request.Get(Name, Token) or not Token.IsValue() then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(TextErr, Name, Maximum), Name, RequestValue(Request, Name), StrSubstNo(TextExpectedLbl, Maximum));
        Token.WriteTo(Serialized);
        if CopyStr(Serialized, 1, 1) <> '"' then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(TextErr, Name, Maximum), Name, RequestValue(Request, Name), StrSubstNo(TextExpectedLbl, Maximum));
        Value := Token.AsValue().AsText();
        if (Value.Trim() = '') or (StrLen(Value) > Maximum) then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(TextErr, Name, Maximum), Name, RequestValue(Request, Name), StrSubstNo(TextExpectedLbl, Maximum));
        exit(Value);
    end;

    local procedure SelectLines(var Argument: Record "Message Argument ori"; Request: JsonObject; Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line")
    var
        SelectedLine: Record "Item Journal Line";
        Token: JsonToken;
        Entry: JsonToken;
        Ids: List of [Guid];
        Id: Guid;
        FilterText: Text;
        Serialized: Text;
    begin
        if not Request.Get('lineSystemIds', Token) then
            exit;
        if not Token.IsArray() then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, SelectionErr, 'lineSystemIds', RequestValue(Request, 'lineSystemIds'), SelectionErr);
        if Token.AsArray().Count() = 0 then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, SelectionErr, 'lineSystemIds', RequestValue(Request, 'lineSystemIds'), SelectionErr);
        foreach Entry in Token.AsArray() do begin
            Entry.WriteTo(Serialized);
            if not Entry.IsValue() or (CopyStr(Serialized, 1, 1) <> '"') then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, SelectionErr, 'lineSystemIds', RequestValue(Request, 'lineSystemIds'), SelectionErr);
            if not Evaluate(Id, Entry.AsValue().AsText()) or IsNullGuid(Id) then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, SelectionErr, 'lineSystemIds', RequestValue(Request, 'lineSystemIds'), SelectionErr);
            if Ids.Contains(Id) then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, SelectionErr, 'lineSystemIds', RequestValue(Request, 'lineSystemIds'), SelectionErr);
            Ids.Add(Id);
            if not SelectedLine.GetBySystemId(Id) then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, SelectionErr, 'lineSystemIds', RequestValue(Request, 'lineSystemIds'), SelectionErr);
            if (SelectedLine."Journal Template Name" <> Batch."Journal Template Name") or (SelectedLine."Journal Batch Name" <> Batch.Name) then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, SelectionErr, 'lineSystemIds', RequestValue(Request, 'lineSystemIds'), SelectionErr);
            if FilterText <> '' then
                FilterText += '|';
            FilterText += Format(SelectedLine."Line No.", 0, 9);
        end;
        Line.SetFilter("Line No.", FilterText);
    end;

    /// <summary>Reports the existing journal write requirement before the generic operation gate, without inferring which write right is missing.</summary>
    procedure AssertJournalWritePermission(var Argument: Record "Message Argument ori"): Boolean
    var
        Line: Record "Item Journal Line";
        WriteDeniedLbl: Label 'The caller has no write permission on the %1 table.', Comment = '%1 = table name. is-IS=Notandinn hefur ekki skrifheimild á töfluna %1.';
        WriteNextLbl: Label 'Ask an administrator for the existing Item Journal Line insert, modify and delete permissions required by this operation.', Comment = 'is-IS=Biddu kerfisstjóra um þær stofnunar-, breytinga- og eyðingarheimildir á Item Journal Line sem aðgerðin krefst.';
    begin
        if Line.WritePermission() then
            exit(true);
        Argument.RespondWithError("Bifrost Error Code ori"::PermissionDenied, StrSubstNo(WriteDeniedLbl, Line.TableCaption()), '', '', '', WriteNextLbl);
        exit(false);
    end;

    /// <summary>Classifies a journal batch for the calculate message types: 0 = empty, 1 = only BC's post-posting placeholder lines (safe to delete), 2 = holds a real or tracking-linked line, 3 = a safety right is missing (MissingRightText names it). Reads Reservation Entry and Tracking Specification only for a placeholder-only batch, and never writes.</summary>
    procedure ClassifyPlaceholderBatch(var Line: Record "Item Journal Line"; var MissingRightText: Text): Integer
    var
        Probe: Record "Item Journal Line";
        Reservation: Record "Reservation Entry";
        Specification: Record "Tracking Specification";
        ReadDeniedLbl: Label 'The caller has no read permission on the %1 table.', Comment = '%1 = table name. is-IS=Notandinn hefur ekki lesheimild á töfluna %1.';
        WriteDeniedLbl: Label 'The caller has no write permission on the %1 table.', Comment = '%1 = table name. is-IS=Notandinn hefur ekki skrifheimild á töfluna %1.';
    begin
        Probe.CopyFilters(Line);
        if Probe.IsEmpty() then
            exit(0);
        if Probe.FindSet() then
            repeat
                if not IsPlaceholderValues(Probe) then
                    exit(2);
            until Probe.Next() = 0;
        // The safety reads must be possible before any row is judged unlinked; an unverifiable check refuses.
        if not Reservation.ReadPermission() then begin
            MissingRightText := StrSubstNo(ReadDeniedLbl, Reservation.TableCaption());
            exit(3);
        end;
        if not Specification.ReadPermission() then begin
            MissingRightText := StrSubstNo(ReadDeniedLbl, Specification.TableCaption());
            exit(3);
        end;
        if not Probe.WritePermission() then begin
            MissingRightText := StrSubstNo(WriteDeniedLbl, Probe.TableCaption());
            exit(3);
        end;
        Probe.FindSet();
        repeat
            if IsTrackingLinked(Probe) then
                exit(2);
        until Probe.Next() = 0;
        exit(1);
    end;

    /// <summary>Deletes the verified placeholder lines of a batch; call only after ClassifyPlaceholderBatch returned 1.</summary>
    procedure DeletePlaceholderLines(var Line: Record "Item Journal Line")
    var
        Doomed: Record "Item Journal Line";
    begin
        Doomed.CopyFilters(Line);
        Doomed.DeleteAll(true);
    end;

    local procedure IsPlaceholderValues(var Line: Record "Item Journal Line"): Boolean
    begin
        if Line."Item No." <> '' then
            exit(false);
        if (Line.Quantity <> 0) or (Line."Qty. (Calculated)" <> 0) or (Line."Qty. (Phys. Inventory)" <> 0) then
            exit(false);
        if (Line."Unit Cost (Revalued)" <> 0) or (Line."Inventory Value (Revalued)" <> 0) then
            exit(false);
        if (Line."Lot No." <> '') or (Line."Serial No." <> '') or (Line."Package No." <> '') then
            exit(false);
        exit((Line."New Lot No." = '') and (Line."New Serial No." = '') and (Line."New Package No." = ''));
    end;

    local procedure IsTrackingLinked(var Line: Record "Item Journal Line"): Boolean
    var
        Reservation: Record "Reservation Entry";
        Specification: Record "Tracking Specification";
    begin
        Line.SetReservEntrySourceFilters(Reservation, false);
        if not Reservation.IsEmpty() then
            exit(true);
        Specification.SetSourceFilter(Database::"Item Journal Line", Line."Entry Type".AsInteger(), Line."Journal Template Name", Line."Line No.", false);
        Specification.SetSourceFilter(Line."Journal Batch Name", 0);
        exit(not Specification.IsEmpty());
    end;

    /// <summary>True when the filtered lines hold nothing to post: no line at all, or only the blank lines that Business Central leaves after posting.</summary>
    procedure HasNoPostableLines(var Line: Record "Item Journal Line"): Boolean
    var
        Candidate: Record "Item Journal Line";
    begin
        Candidate.CopyFilters(Line);
        if Candidate.FindSet() then
            repeat
                if not IsPlaceholderValues(Candidate) then
                    exit(false);
                if IsTrackingLinked(Candidate) then
                    exit(false);
            until Candidate.Next() = 0;
        exit(true);
    end;

    // A lineSystemIds selection of leftover lines only is refused like the empty batch; physical inventory has its own filter.
    local procedure RefuseLeftoverSelection(var Argument: Record "Message Argument ori"; JournalType: Enum "Item Journal Template Type"; Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line"): Boolean
    begin
        if JournalType <> JournalType::Transfer then
            exit(false);
        if not HasNoPostableLines(Line) then
            exit(false);
        Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(ReclassEmptyErr, Batch."Journal Template Name", Batch.Name), 'journalBatchName', Batch.Name, ReclassExpectedLbl, ReclassNextLbl);
        exit(true);
    end;

    local procedure ExcludeEmptyPhysicalLines(var Line: Record "Item Journal Line")
    begin
        if Line.FindSet() then
            repeat
                // Only the empty row left by the native page is ignored; malformed nonempty rows still fail validation.
                if (Line."Item No." <> '') or (Line.Quantity <> 0) or (Line."Qty. (Phys. Inventory)" <> 0) or (Line."Qty. (Calculated)" <> 0) then
                    Line.Mark(true);
            until Line.Next() = 0;
        Line.MarkedOnly(true);
    end;

    local procedure ReadLines(var Argument: Record "Message Argument ori"; var Line: Record "Item Journal Line"; JournalType: Enum "Item Journal Template Type"; var Results: JsonArray)
    var
        Result: JsonObject;
    begin
        if not Line.FindSet() then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::PreconditionFailed, EmptyErr, 'batchName', Line."Journal Batch Name", EmptyExpectedLbl);
        repeat
            // Dedicated reclassification must never post adjustment entries hidden in a Transfer template.
            if JournalType = JournalType::Transfer then
                Line.TestField("Entry Type", Line."Entry Type"::Transfer)
            else
                if not TryCheckLine(Line, JournalType) then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::BusinessCentralError, GetLastErrorText(), 'lineNo', Format(Line."Line No.", 0, 9), Line."Document No.");
            Clear(Result);
            Result.Add('systemId', Format(Line.SystemId, 0, 4));
            Result.Add('lineNo', Line."Line No.");
            Result.Add('itemNo', Line."Item No.");
            Result.Add('quantity', Line.Quantity);
            Result.Add('locationCode', Line."Location Code");
            Result.Add('newLocationCode', Line."New Location Code");
            Result.Add('binCode', Line."Bin Code");
            Result.Add('newBinCode', Line."New Bin Code");
            Result.Add('lotNo', Line."Lot No.");
            Result.Add('newLotNo', Line."New Lot No.");
            Result.Add('serialNo', Line."Serial No.");
            Result.Add('newSerialNo', Line."New Serial No.");
            Result.Add('packageNo', Line."Package No.");
            Result.Add('newPackageNo', Line."New Package No.");
            AddLineTracking(Line, Result);
            Results.Add(Result);
        until Line.Next() = 0;
        Line.FindFirst();
    end;

    local procedure AddLineTracking(Line: Record "Item Journal Line"; var Result: JsonObject)
    var
        Reservation: Record "Reservation Entry";
        Tracking: JsonArray;
        TrackingEntry: JsonObject;
        TrackingToken: JsonToken;
        FieldName: Text;
        TrackingFields: List of [Text];
    begin
        // Native item tracking belongs to the source reservation rows, not normally to journal fields.
        Reservation.ReadIsolation := IsolationLevel::ReadCommitted;
        // The broader helper also filters by blank journal tracking fields and would hide page assignments.
        Line.SetReservEntrySourceFilters(Reservation, false);
        if Reservation.FindSet() then
            repeat
                if Reservation.TrackingExists() then begin
                    Clear(TrackingEntry);
                    TrackingEntry.Add('lotNo', Reservation."Lot No.");
                    TrackingEntry.Add('newLotNo', Reservation."New Lot No.");
                    TrackingEntry.Add('serialNo', Reservation."Serial No.");
                    TrackingEntry.Add('newSerialNo', Reservation."New Serial No.");
                    TrackingEntry.Add('packageNo', Reservation."Package No.");
                    TrackingEntry.Add('newPackageNo', Reservation."New Package No.");
                    TrackingEntry.Add('quantityBase', Abs(Reservation."Quantity (Base)"));
                    Tracking.Add(TrackingEntry);
                end;
            until Reservation.Next() = 0;
        Result.Add('tracking', Tracking);
        // Keep the original scalar contract for a single assignment. Multiple assignments are explicit.
        if Tracking.Count() = 1 then begin
            TrackingFields.Add('lotNo');
            TrackingFields.Add('newLotNo');
            TrackingFields.Add('serialNo');
            TrackingFields.Add('newSerialNo');
            TrackingFields.Add('packageNo');
            TrackingFields.Add('newPackageNo');
            foreach FieldName in TrackingFields do begin
                TrackingEntry.Get(FieldName, TrackingToken);
                Result.Replace(FieldName, TrackingToken);
            end;
        end;
    end;

    [TryFunction]
    local procedure TryCheckLine(var Line: Record "Item Journal Line"; JournalType: Enum "Item Journal Template Type")
    var
        CheckLine: Codeunit "Item Jnl.-Check Line";
    begin
        CheckLineType(Line, JournalType);
        CheckLine.RunCheck(Line);
    end;

    local procedure CheckLineType(Line: Record "Item Journal Line"; JournalType: Enum "Item Journal Template Type")
    var
        Item: Record Item;
    begin
        if not (JournalType in [JournalType::"Phys. Inventory", JournalType::Transfer]) then
            Error(BatchErr);
        if JournalType = JournalType::Transfer then begin
            Line.TestField("Item No.");
            Item.Get(Line."Item No.");
            Item.TestField(Blocked, false);
            Line.TestField("Entry Type", Line."Entry Type"::Transfer);
            exit;
        end;
        Line.TestField("Item No.");
        Item.Get(Line."Item No.");
        Item.TestField(Blocked, false);
        Line.TestField("Phys. Inventory", true);
        if not (Line."Entry Type" in [Line."Entry Type"::"Positive Adjmt.", Line."Entry Type"::"Negative Adjmt."]) then
            Line.FieldError("Entry Type");
        Line.TestField("Value Entry Type", Line."Value Entry Type"::"Direct Cost");
        Line.TestField("Item Charge No.", '');
    end;

    local procedure AddProblem(var Problems: JsonArray; Code: Text; MessageText: Text; Parameter: Text)
    var
        Problem: JsonObject;
    begin
        Problem.Add('code', Code);
        Problem.Add('error', MessageText);
        Problem.Add('parameter', Parameter);
        Problem.Add('nextStep', NextStepLbl);
        Problems.Add(Problem);
    end;

    local procedure AddBatch(var Response: JsonObject; Batch: Record "Item Journal Batch")
    begin
        Response.Add('status', 'Success');
        Response.Add('templateName', Batch."Journal Template Name");
        Response.Add('batchName', Batch.Name);
    end;

    local procedure SetResponse(var Argument: Record "Message Argument ori"; Response: JsonObject)
    begin
        Argument.SetResponseJson(Response);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    /// <summary>Posts the native revaluation batch with commits suppressed inside the owning process transaction.</summary>
    procedure PostRevaluation(var Argument: Record "Message Argument ori")
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Register: Record "Item Register";
        PostBatch: Codeunit "Item Jnl.-Post Batch";
        Response: JsonObject;
        LinesToPost: Integer;
        TotalQuantity: Decimal;
        TotalAmount: Decimal;
    begin
        CheckPostParameters(Argument, Argument.GetRequestJson(), true);
        if not ResolveRevaluationBatch(Argument, Batch, Line) then
            exit;
        Line.LockTable();
        ReadTotals(Argument, Line, LinesToPost, TotalQuantity, TotalAmount);
        PostBatch.SetSuppressCommit(true);
        PostBatch.Run(Line);
        if (Line."Line No." = 0) or not Register.Get(Line."Line No.") then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::BusinessCentralError, NothingPostedErr, 'batchName', Batch.Name, RegisterExpectedLbl);
        Response.Add('status', 'Success');
        Response.Add('templateName', Batch."Journal Template Name");
        Response.Add('batchName', Batch.Name);
        Response.Add('linesPosted', LinesToPost);
        Response.Add('totalQuantity', TotalQuantity);
        Response.Add('totalAmount', TotalAmount);
        Response.Add('itemRegisterNo', Register."No.");
        Response.Add('fromEntryNo', Register."From Entry No.");
        Response.Add('toEntryNo', Register."To Entry No.");
        Response.Add('fromValueEntryNo', Register."From Value Entry No.");
        Response.Add('toValueEntryNo', Register."To Value Entry No.");
        SetResponse(Argument, Response);
    end;

    /// <summary>Runs native posting preview and serializes only captured rolled-back entries through the public Foundation helper.</summary>
    procedure PreviewRevaluation(var Argument: Record "Message Argument ori")
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        TempDocumentEntry: Record "Document Entry" temporary;
        NativePreview: Codeunit "Gen. Jnl.-Post Preview";
        ItemPost: Codeunit "Item Jnl.-Post";
        Handler: Codeunit "Posting Preview Event Handler";
        PreviewHelper: Codeunit "Posting Preview Helper ori";
        Fields: List of [Text];
        PreviewEntries: JsonArray;
        Totals: JsonObject;
        Response: JsonObject;
        LinesToPost: Integer;
        EntryCount: Integer;
        GLEntryCount: Integer;
        TotalQuantity: Decimal;
        TotalAmount: Decimal;
        Balanced: Boolean;
    begin
        CheckPostParameters(Argument, Argument.GetRequestJson(), false);
        if not ResolveRevaluationBatch(Argument, Batch, Line) then
            exit;
        ReadTotals(Argument, Line, LinesToPost, TotalQuantity, TotalAmount);
        BindSubscription(ItemPost);
        NativePreview.SetContext(ItemPost, Line);
        if NativePreview.Run() then;
        UnbindSubscription(ItemPost);
        if not NativePreview.IsSuccess() then begin
            PreviewHelper.RespondWithPreviewError(Argument, GetLastErrorText(), RevalNextStepLbl);
            exit;
        end;
        NativePreview.GetPreviewHandler(Handler);
        PreviewHelper.GetPreviewFieldNames(Fields);
        Handler.FillDocumentEntry(TempDocumentEntry);
        if TempDocumentEntry.FindSet() then
            repeat
                PreviewHelper.AddTableToPreview(PreviewEntries, Handler, TempDocumentEntry."Table ID", TempDocumentEntry."Table Name", Fields);
            until TempDocumentEntry.Next() = 0;
        if not PreviewHelper.EvaluatePreviewOutcome(Argument, PreviewEntries, Handler, RevalNextStepLbl, Totals, Balanced, EntryCount, GLEntryCount) then
            exit;
        Response.Add('status', 'Success');
        Response.Add('templateName', Batch."Journal Template Name");
        Response.Add('batchName', Batch.Name);
        Response.Add('linesToPost', LinesToPost);
        Response.Add('rollback', true);
        Response.Add('preview', PreviewEntries);
        Response.Add('totals', Totals);
        PreviewHelper.AddEntryCounts(Response, EntryCount, GLEntryCount);
        SetResponse(Argument, Response);
    end;

    local procedure ResolveRevaluationBatch(var Argument: Record "Message Argument ori"; var Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line"): Boolean
    var
        JournalTemplate: Record "Item Journal Template";
        TemplateName: Code[10];
        BatchName: Code[10];
        BatchId: Guid;
        Request: JsonObject;
        Parts: List of [Text];
        Identifier: Text;
    begin
        Request := Argument.GetRequestJson();
        if Argument.Subject <> '' then begin
            if not Evaluate(BatchId, Argument.Subject) then begin
                Parts := Argument.Subject.Split('|');
                if Parts.Count() <> 2 then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, RevalBatchErr, 'batchName', Argument.Subject, RevalBatchErr);
                if (StrLen(Parts.Get(1)) > 10) or (StrLen(Parts.Get(2)) > 10) or (Parts.Get(1) = '') or (Parts.Get(2) = '') then
                    RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, RevalBatchErr, 'batchName', Argument.Subject, RevalBatchErr);
                TemplateName := CopyStr(Parts.Get(1), 1, 10);
                BatchName := CopyStr(Parts.Get(2), 1, 10);
            end;
        end else begin
            foreach Identifier in Request.Keys() do
                if Identifier in ['batchId', 'id', 'systemId', 'recordSystemId'] then begin
                    if not IsNullGuid(BatchId) then
                        RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, RevalBatchErr, 'batchName', Argument.Subject, RevalBatchErr);
                    if not Evaluate(BatchId, ReadText(Request, Identifier, Argument, 50)) or IsNullGuid(BatchId) then
                        RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, RevalBatchErr, 'batchName', Argument.Subject, RevalBatchErr);
                end;
            if IsNullGuid(BatchId) then begin
                TemplateName := CopyStr(ReadText(Request, 'templateName', Argument, 10), 1, 10);
                BatchName := CopyStr(ReadText(Request, 'batchName', Argument, 10), 1, 10);
            end;
        end;
        if not IsNullGuid(BatchId) then begin
            if not Batch.GetBySystemId(BatchId) then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, RevalBatchErr, 'batchName', Argument.Subject, RevalBatchErr);
        end else
            if not Batch.Get(TemplateName, BatchName) then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::RecordNotFound, RevalBatchErr, 'batchName', TemplateName + '|' + BatchName, RevalBatchErr);
        JournalTemplate.Get(Batch."Journal Template Name");
        JournalTemplate.TestField(Type, JournalTemplate.Type::Revaluation);
        JournalTemplate.TestField(Recurring, false);
        FilterLines(Batch, Line);
        exit(true);
    end;

    local procedure FilterLines(Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line")
    begin
        Line.Reset();
        Line.SetRange("Journal Template Name", Batch."Journal Template Name");
        Line.SetRange("Journal Batch Name", Batch.Name);
    end;

    local procedure ReadTotals(var Argument: Record "Message Argument ori"; var Line: Record "Item Journal Line"; var LinesToPost: Integer; var TotalQuantity: Decimal; var TotalAmount: Decimal)
    begin
        if HasNoPostableLines(Line) then
            RaiseRefusal(Argument, "Bifrost Error Code ori"::PreconditionFailed, RevalEmptyErr, 'batchName', Line."Journal Batch Name", EmptyExpectedLbl);
        Line.FindSet();
        repeat
            if not TryCheckRevaluationLine(Line) then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::BusinessCentralError, GetLastErrorText(), 'lineNo', Format(Line."Line No.", 0, 9), Line."Document No.");
            LinesToPost += 1;
            TotalQuantity += Line.Quantity;
            TotalAmount += Line.Amount;
        until Line.Next() = 0;
        Line.FindFirst();
    end;

    [TryFunction]
    local procedure TryCheckRevaluationLine(Line: Record "Item Journal Line")
    begin
        Line.TestField("Item No.");
        Line.TestField("Value Entry Type", Line."Value Entry Type"::Revaluation);
    end;

    local procedure RaiseTemplateRefusal(var Argument: Record "Message Argument ori"; Code: Enum "Bifrost Error Code ori"; MessageText: Text; TemplateName: Code[10])
    begin
        Argument.AddError(Code, MessageText, 'templateName', TemplateName, PhysicalTemplateExpectedLbl, PhysicalTemplateNextStepLbl);
        Argument.RaiseCollectedErrors(Code, MessageText);
    end;

    /// <summary>Documents the shared physical inventory batch refusals with the same localized text and codes used at runtime.</summary>
    procedure AddPhysicalBatchErrors(var Errors: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(TextExpectedLbl, 10), RequestNextStepLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, AllowedParameterLbl, RequestNextStepLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, BatchErr, RequestNextStepLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::RecordNotFound, MissingBatchErr, MissingBatchNextLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, PhysicalTemplateErr, PhysicalTemplateNextStepLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PreconditionFailed, NonrecurringTemplateErr, PhysicalTemplateNextStepLbl));
    end;

    /// <summary>Documents count shape and scalar format refusals using the localized runtime label.</summary>
    procedure AddPhysicalCountErrors(var Errors: JsonArray)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, CountsErr, RequestNextStepLbl));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, CountsErr, RequestNextStepLbl));
    end;

    local procedure RaiseRefusal(var Argument: Record "Message Argument ori"; Code: Enum "Bifrost Error Code ori"; MessageText: Text; Parameter: Text; Received: Text; Expected: Text)
    begin
        Argument.AddError(Code, MessageText, Parameter, Received, Expected, RequestNextStepLbl);
        Argument.RaiseCollectedErrors(Code, MessageText);
    end;

    local procedure RequestValue(Request: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
        Serialized: Text;
    begin
        if not Request.Get(Name, Token) then
            exit('<missing>');
        Token.WriteTo(Serialized);
        exit(Serialized);
    end;

    local procedure CheckPostParameters(var Argument: Record "Message Argument ori"; Request: JsonObject; Posting: Boolean)
    var
        ParameterName: Text;
    begin
        foreach ParameterName in Request.Keys() do
            if not ((ParameterName in ['templateName', 'batchName', 'batchId', 'id', 'systemId', 'recordSystemId']) or
                    (Posting and (ParameterName = 'expectedCount'))) then
                RaiseRefusal(Argument, "Bifrost Error Code ori"::InvalidParameter, StrSubstNo(RevalParameterErr, ParameterName), ParameterName, RequestValue(Request, ParameterName), AllowedParameterLbl);
    end;

    /// <summary>Validates a physical inventory batch and its lines before confirmation. Does not post.</summary>
    procedure ConfirmPhysicalPost(var Argument: Record "Message Argument ori"; var BatchName: Text): Boolean
    var
        Answered: Boolean;
    begin
        if not TryConfirmPhysicalPost(Argument, Answered, BatchName) then begin
            RespondWithFailure(Argument);
            exit(false);
        end;
        exit(not Answered);
    end;

    /// <summary>Validates a revaluation batch and its lines before confirmation. Does not post.</summary>
    procedure ConfirmRevaluationPost(var Argument: Record "Message Argument ori"; var BatchName: Text): Boolean
    var
        Answered: Boolean;
    begin
        if not TryConfirmRevaluationPost(Argument, Answered, BatchName) then begin
            RespondWithFailure(Argument);
            exit(false);
        end;
        exit(not Answered);
    end;

    [TryFunction]
    local procedure TryConfirmPhysicalPost(var Argument: Record "Message Argument ori"; var Answered: Boolean; var BatchName: Text)
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
    begin
        Answered := false;
        CheckParameters(Argument, Argument.GetRequestJson(), '', true);
        if not ResolveSelection(Argument, "Item Journal Template Type"::"Phys. Inventory", Batch, Line) then begin
            Answered := true;
            exit;
        end;
        ExcludeEmptyPhysicalLines(Line);
        if Line.IsEmpty() then begin
            Argument.RespondWithError("Bifrost Error Code ori"::PreconditionFailed, EmptyErr, 'journalBatchName', Batch.Name, EmptyExpectedLbl, NextStepLbl);
            Answered := true;
            exit;
        end;
        BatchName := Batch."Journal Template Name" + '|' + Batch.Name;
    end;

    [TryFunction]
    local procedure TryConfirmRevaluationPost(var Argument: Record "Message Argument ori"; var Answered: Boolean; var BatchName: Text)
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        LinesToPost: Integer;
        TotalQuantity: Decimal;
        TotalAmount: Decimal;
    begin
        Answered := false;
        CheckPostParameters(Argument, Argument.GetRequestJson(), true);
        if not ResolveRevaluationBatch(Argument, Batch, Line) then begin
            Answered := true;
            exit;
        end;
        ReadTotals(Argument, Line, LinesToPost, TotalQuantity, TotalAmount);
        BatchName := Batch."Journal Template Name" + '|' + Batch.Name;
    end;
}
