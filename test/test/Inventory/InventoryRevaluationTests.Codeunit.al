namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Inventory.Costing;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Setup;
using Microsoft.Inventory.Tracking;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>Self-posted stock proves native revaluation calculation, preview, posting and refusal boundaries.</summary>
codeunit 96941 "Inventory Revaluation Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        ContractLibrary: Codeunit "Inventory Test Library ori";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryCosting: Codeunit "Library - Costing";
        Revaluation: Codeunit "Inventory Native Journal ori";
        SessionLanguageId: Integer;

    /// <summary>Issue 306 AC2/AC3: the Icelandic dispatcher preview preserves the native rollback guarantees.</summary>
    [Test]
    procedure PreviewRollbackIcelandic()
    var
        SavedLanguage: Integer;
    begin
        InitializeLanguage();
        // Story 306 AC2/AC3 | Time: WorkDate | Risk: Outbound routing persists native preview changes.
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        PreviewAndAssertRollback();
        GlobalLanguage(SavedLanguage);
    end;

    /// <summary>Native preview captures revaluation value entries and preserves journal/ledger rows exactly.</summary>
    [Test]
    procedure Scenario_AC05_Preview_RollsBackNativeLedgerChanges()
    begin
        InitializeLanguage();
        PreviewAndAssertRollback();
    end;

    local procedure PreviewAndAssertRollback()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        ValueEntry: Record "Value Entry";
        GLEntry: Record "G/L Entry";
        Register: Record "Item Register";
        TempArgument: Record "Message Argument ori" temporary;
        DispatcherHelper: Codeunit "Assembly Order Test Helper";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        ValuesBefore: Integer;
        GLBefore: Integer;
        RegistersBefore: Integer;
    begin
        CreateProposal(Item, Batch, Line);
        ValuesBefore := ValueEntry.Count();
        GLBefore := GLEntry.Count();
        RegistersBefore := Register.Count();
        InitArgument(TempArgument, Batch, Request);
        Commit();
        DispatcherHelper.ProcessMessage("Message Type ori"::"Inventory.Revaluation.PreviewPost", TempArgument.Subject, Request, Response);
        ContractLibrary.AssertResponseContract("Message Type ori"::"Inventory.Revaluation.PreviewPost", Response);
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), 'Native posting preview succeeds.');
        Response.Get('rollback', Token);
        Assert.IsTrue(Token.AsValue().AsBoolean(), 'Native rollback reported.');
        Response.Get('preview', Token);
        Assert.IsTrue(Token.AsArray().Count() > 0, 'Actual predicted ledger entries, not echoed journal lines.');
        Assert.AreEqual(ValuesBefore, ValueEntry.Count(), 'No value entries committed.');
        Assert.AreEqual(GLBefore, GLEntry.Count(), 'No G/L entries committed.');
        Assert.AreEqual(RegistersBefore, Register.Count(), 'No item register committed.');
        FilterLines(Batch, Line);
        Assert.AreEqual(1, Line.Count(), 'Journal proposal preserved.');
        Line.FindFirst();
        Assert.AreEqual(40, Line."Inventory Value (Revalued)", 'Proposed value preserved.');
    end;

    /// <summary>Native posting emits the actual item register/value entry range and clears only the selected batch.</summary>
    [Test]
    procedure Scenario_AC06_Post_ReturnsActualRegisterAndValue()
    var
        Item: Record Item;
        OtherItem: Record Item;
        Batch: Record "Item Journal Batch";
        OtherBatch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        OtherLine: Record "Item Journal Line";
        ValueEntry: Record "Value Entry";
        Register: Record "Item Register";
        TempArgument: Record "Message Argument ori" temporary;
        Process: Codeunit "Inventory Write Process ori";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        InitializeLanguage();
        CreateProposal(Item, Batch, Line);
        CreateProposal(OtherItem, OtherBatch, OtherLine);
        InitArgument(TempArgument, Batch, Request);
        Commit();
        Process.SetOperation('RevaluationPost');
        Assert.IsTrue(Process.Run(TempArgument), GetLastErrorText());
        Response := TempArgument.GetResponseJson();
        ContractLibrary.AssertResponseContract("Message Type ori"::"Inventory.Revaluation.Post", Response);
        Response.Get('itemRegisterNo', Token);
        Register.Get(Token.AsValue().AsInteger());
        Response.Get('fromValueEntryNo', Token);
        Assert.AreEqual(Register."From Value Entry No.", Token.AsValue().AsInteger(), 'Actual register start.');
        Response.Get('toValueEntryNo', Token);
        Assert.AreEqual(Register."To Value Entry No.", Token.AsValue().AsInteger(), 'Actual register end.');
        ValueEntry.SetRange("Entry No.", Register."From Value Entry No.", Register."To Value Entry No.");
        ValueEntry.SetRange("Item No.", Item."No.");
        ValueEntry.SetRange("Entry Type", ValueEntry."Entry Type"::Revaluation);
        ValueEntry.CalcSums("Cost Amount (Actual)");
        Assert.AreEqual(16, ValueEntry."Cost Amount (Actual)", 'Native revaluation delta 40 minus 24.');
        FilterLines(Batch, Line);
        Assert.IsTrue(Line.FindFirst(), 'Native posting creates its next blank journal line.');
        Assert.IsTrue(Line.EmptyLine(), 'Native replacement row is empty.');
        Line.SetFilter("Item No.", '<>%1', '');
        Assert.IsTrue(Line.IsEmpty(), 'No posted item proposal remains in the batch.');
        FilterLines(OtherBatch, OtherLine);
        Assert.AreEqual(1, OtherLine.Count(), 'Unselected batch preserved.');
        Response.Get('linesPosted', Token);
        Assert.AreEqual(1, Token.AsValue().AsInteger(), 'Actual nonempty native line count.');
    end;

    /// <summary>A valid first line followed by an invalid second line cannot leave partial native postings.</summary>
    [Test]
    procedure Scenario_AC06_PostFailure_PreservesJournalAndLedgers()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        InvalidLine: Record "Item Journal Line";
        ValueEntry: Record "Value Entry";
        Register: Record "Item Register";
        TempArgument: Record "Message Argument ori" temporary;
        Process: Codeunit "Inventory Write Process ori";
        Request: JsonObject;
        ValuesBefore: Integer;
        RegistersBefore: Integer;
    begin
        InitializeLanguage();
        CreateProposal(Item, Batch, Line);
        InvalidLine := Line;
        InvalidLine."Line No." += 10000;
        InvalidLine."Posting Date" := 0D;
        InvalidLine.Insert(false);
        ValuesBefore := ValueEntry.Count();
        RegistersBefore := Register.Count();
        InitArgument(TempArgument, Batch, Request);
        Commit();
        Process.SetOperation('RevaluationPost');
        Assert.IsFalse(Process.Run(TempArgument), 'Native invalid date fails the whole process.');
        Assert.IsTrue(GetLastErrorText() <> '', 'Actual native failure retained.');
        Assert.AreEqual(ValuesBefore, ValueEntry.Count(), 'No partial ledger write.');
        Assert.AreEqual(RegistersBefore, Register.Count(), 'No partial register.');
        FilterLines(Batch, Line);
        Assert.AreEqual(2, Line.Count(), 'Both journal lines survive refusal.');
    end;

    /// <summary>Post refuses a non-Revaluation journal before native work.</summary>
    [Test]
    procedure Post_WrongTemplate_Refuses()
    var
        Batch: Record "Item Journal Batch";
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateBatch(Batch, Batch."Template Type"::Item);
        InitArgument(TempArgument, Batch, Request);
        Commit();
        asserterror Revaluation.PostRevaluation(TempArgument);
        // The native refusal names the template type by its caption in the session language.
        Assert.ExpectedError(Format(Batch."Template Type"::Revaluation));
    end;

    /// <summary>Preview refuses a non-Revaluation journal before native work.</summary>
    [Test]
    procedure Preview_WrongTemplate_Refuses()
    var
        Batch: Record "Item Journal Batch";
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        InitializeLanguage();
        CreateBatch(Batch, Batch."Template Type"::Item);
        InitArgument(TempArgument, Batch, Request);
        Commit();
        asserterror Revaluation.PreviewRevaluation(TempArgument);
        // The native refusal names the template type by its caption in the session language.
        Assert.ExpectedError(Format(Batch."Template Type"::Revaluation));
    end;

    /// <summary>The process rolls back an error after actual native value-entry insertion, not merely prevalidation.</summary>
    [Test]
    procedure Post_AfterNativeInsertFailure_RollsBackActualWrite()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        ValueEntry: Record "Value Entry";
        TempArgument: Record "Message Argument ori" temporary;
        Process: Codeunit "Inventory Write Process ori";
        Observer: Codeunit "Inv Revaluation Observer";
        Request: JsonObject;
        ValuesBefore: Integer;
    begin
        InitializeLanguage();
        CreateProposal(Item, Batch, Line);
        ValuesBefore := ValueEntry.Count();
        InitArgument(TempArgument, Batch, Request);
        Observer.SetItem(Item."No.");
        BindSubscription(Observer);
        Commit();
        Process.SetOperation('RevaluationPost');
        Assert.IsFalse(Process.Run(TempArgument), 'Post-insert failure rolls back the process.');
        Assert.ExpectedError('Owned revaluation failure after native value entry insertion');
        UnbindSubscription(Observer);
        Assert.AreEqual(ValuesBefore, ValueEntry.Count(), 'The real inserted value entry was rolled back.');
        FilterLines(Batch, Line);
        Assert.AreEqual(1, Line.Count(), 'Proposal survives failed native posting.');
    end;

    /// <summary>LIFO revaluation preserves native preview rollback and posts the exact owned value delta.</summary>
    [Test]
    procedure Revaluation_LIFO_NativePreviewAndPost()
    begin
        InitializeLanguage();
        VerifyCostingMethod("Costing Method"::LIFO);
    end;

    /// <summary>Average revaluation preserves native preview rollback and posts the exact owned value delta.</summary>
    [Test]
    procedure Revaluation_Average_NativePreviewAndPost()
    begin
        InitializeLanguage();
        VerifyCostingMethod("Costing Method"::Average);
    end;

    /// <summary>Standard revaluation preserves native preview rollback and posts the exact owned value delta.</summary>
    [Test]
    procedure Revaluation_Standard_NativePreviewAndPost()
    begin
        InitializeLanguage();
        VerifyCostingMethod("Costing Method"::Standard);
    end;

    /// <summary>Specific costing revalues the exact two serial-number entries through native preview and posting.</summary>
    [Test]
    procedure Revaluation_Specific_NativeSerialPreviewAndPost()
    begin
        InitializeLanguage();
        VerifyCostingMethod("Costing Method"::Specific);
    end;

    local procedure VerifyCostingMethod(Method: Enum "Costing Method")
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        ValueEntry: Record "Value Entry";
        Ledger: Record "Item Ledger Entry";
        TempArgument: Record "Message Argument ori" temporary;
        Process: Codeunit "Inventory Write Process ori";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        ValuesBefore: Integer;
        LedgersBefore: Integer;
    begin
        CreateStockWithMethod(Item, Method);
        CreateBatch(Batch, Batch."Template Type"::Revaluation);
        CalculationRequest(Request, Item."No.");
        if Method = Method::Average then
            Request.Add('calculatePer', 'Item');
        InitArgument(TempArgument, Batch, Request);
        CreateNativeProposal(TempArgument);
        FilterLines(Batch, Line);
        if Method = Method::Specific then
            Assert.AreEqual(2, Line.Count(), 'Each native serial entry has its own proposal.')
        else
            Assert.AreEqual(1, Line.Count(), 'One native proposal for the self-posted item.');
        Line.CalcSums(Quantity, "Inventory Value (Calculated)");
        Assert.AreEqual(24, Line."Inventory Value (Calculated)", 'Native cost before revaluation.');
        Assert.AreEqual(2, Line.Quantity, 'Native remaining quantity.');
        Line.FindSet();
        repeat
            Assert.IsFalse(Line."Update Standard Cost", 'Calculation does not opt into changing the standard cost.');
            if Method = Method::Specific then begin
                Ledger.Get(Line."Applies-to Entry");
                Assert.IsTrue(Ledger."Serial No." in ['RV-SERIAL-1', 'RV-SERIAL-2'], 'Proposal binds one self-posted native serial.');
                Assert.AreEqual(1, Line.Quantity, 'One unit per serial entry.');
                Line.Validate("Inventory Value (Revalued)", 20);
            end else
                Line.Validate("Inventory Value (Revalued)", 40);
            Line.Modify(true);
        until Line.Next() = 0;
        ValuesBefore := ValueEntry.Count();
        LedgersBefore := Ledger.Count();
        Clear(Request);
        InitArgument(TempArgument, Batch, Request);
        Commit();
        Revaluation.PreviewRevaluation(TempArgument);
        Response := TempArgument.GetResponseJson();
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), 'Native preview succeeds for the costing method.');
        Response.Get('preview', Token);
        Assert.IsTrue(Token.AsArray().Count() > 0, 'Preview contains predicted entries.');
        Assert.AreEqual(ValuesBefore, ValueEntry.Count(), 'Preview commits no value entry.');
        Assert.AreEqual(LedgersBefore, Ledger.Count(), 'Preview commits no item entry.');
        FilterLines(Batch, Line);
        if Method = Method::Specific then
            Assert.AreEqual(2, Line.Count(), 'Preview preserves both serial proposals.')
        else
            Assert.AreEqual(1, Line.Count(), 'Preview preserves the proposed journal line.');
        InitArgument(TempArgument, Batch, Request);
        Commit();
        Process.SetOperation('RevaluationPost');
        Assert.IsTrue(Process.Run(TempArgument), GetLastErrorText());
        ValueEntry.SetRange("Item No.", Item."No.");
        ValueEntry.SetRange("Entry Type", ValueEntry."Entry Type"::Revaluation);
        ValueEntry.CalcSums("Cost Amount (Actual)");
        Assert.AreEqual(16, ValueEntry."Cost Amount (Actual)", 'Native posting adds exactly the proposed delta.');
        Assert.AreEqual(LedgersBefore, Ledger.Count(), 'Revaluation creates no quantity movements.');
        Item.Get(Item."No.");
        if Method = Method::Standard then
            Assert.AreEqual(12, Item."Standard Cost", 'Revaluation without update option preserves the standard cost.');
        FilterLines(Batch, Line);
        Line.SetRange("Item No.", Item."No.");
        Assert.IsTrue(Line.IsEmpty(), 'The posted proposal is removed.');
    end;

    /// <summary>Issue 354 AC1, AC3, AC4: the repeated posting is refused as an empty batch and writes nothing.</summary>
    [Test]
    procedure Issue354_Reval_RepeatPost_RefusesEmptyBatch_1033()
    begin
        InitializeLanguage();
        VerifyRepeatedPost(1033, 'The revaluation batch has no lines to post.');
    end;

    /// <summary>Issue 354 AC1: the refusal in Icelandic.</summary>
    [Test]
    procedure Issue354_Reval_RepeatPost_RefusesEmptyBatch_1039()
    begin
        InitializeLanguage();
        VerifyRepeatedPost(1039, 'Endurmatskeyrslan hefur engar línur til að bóka.');
    end;

    /// <summary>Issue 354 AC4: under Omit Commit the refusal is the one an empty batch gives.</summary>
    [Test]
    procedure Issue354_Reval_LeftoverLine_OmitCommit_RefusesEmptyBatch()
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        PreviousLanguage: Integer;
    begin
        InitializeLanguage();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        PostThenKeepLeftover(Batch, Line);
        Request.Add('expectedCount', 1);
        InitArgument(TempArgument, Batch, Request);
        TempArgument."Omit Commit" := true;
        TempArgument.Modify();
        Commit();
        // Under Omit Commit the message type runs the posting directly, so the refusal is raised to the caller.
        asserterror Revaluation.PostRevaluation(TempArgument);
        Assert.ExpectedError('The revaluation batch has no lines to post.');
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>Issue 354 AC5: a blank item with a quantity, or with item tracking, is not a leftover line.</summary>
    [Test]
    procedure Issue354_Reval_NotAPureLeftover_KeepsValidationError()
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Reservation: Record "Reservation Entry";
        LastEntry: Record "Reservation Entry";
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
    begin
        InitializeLanguage();
        PostThenKeepLeftover(Batch, Line);
        Assert.IsTrue(Revaluation.HasNoPostableLines(Line), 'The leftover line alone is nothing to post.');
        Line.Quantity := 1;
        Line.Modify(false);
        Commit();
        Request.Add('expectedCount', 1);
        Response := DispatchRequest("Message Type ori"::"Inventory.Revaluation.Post", Batch."Journal Template Name" + '|' + Batch.Name, Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'BusinessCentralError', Line.FieldCaption("Item No."), 'lineNo');

        Line.Quantity := 0;
        Line.Modify(false);
        if LastEntry.FindLast() then;
        Reservation."Entry No." := LastEntry."Entry No." + 1;
        Reservation."Source Type" := Database::"Item Journal Line";
        Reservation."Source Subtype" := Line."Entry Type".AsInteger();
        Reservation."Source ID" := Line."Journal Template Name";
        Reservation."Source Batch Name" := Line."Journal Batch Name";
        Reservation."Source Ref. No." := Line."Line No.";
        Reservation.Insert(false);
        Assert.IsFalse(Revaluation.HasNoPostableLines(Line), 'A line with item tracking is not a leftover.');
    end;

    /// <summary>Issue 354 AC5, AC6: a batch without any line answers as before.</summary>
    [Test]
    procedure Issue354_Reval_EmptyBatch_AnswersAsBefore()
    var
        Batch: Record "Item Journal Batch";
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
        PreviousLanguage: Integer;
    begin
        InitializeLanguage();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        CreateBatch(Batch, Batch."Template Type"::Revaluation);
        Commit();
        Request.Add('expectedCount', 1);
        Response := DispatchRequest("Message Type ori"::"Inventory.Revaluation.Post", Batch."Journal Template Name" + '|' + Batch.Name, Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'PreconditionFailed', 'The revaluation batch has no lines to post.', 'batchName');
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure PostThenKeepLeftover(var Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line")
    var
        Item: Record Item;
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
    begin
        CreateProposal(Item, Batch, Line);
        Commit();
        Request.Add('expectedCount', 1);
        Response := DispatchRequest("Message Type ori"::"Inventory.Revaluation.Post", Batch."Journal Template Name" + '|' + Batch.Name, Request, ResponseText);
        Assert.AreEqual('Success', Response.GetText('status'), ResponseText);
        FilterLines(Batch, Line);
        Assert.AreEqual(1, Line.Count(), 'Posting leaves one blank line.');
        Line.FindFirst();
    end;

    local procedure VerifyRepeatedPost(LanguageId: Integer; ExpectedText: Text)
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        After: Record "Item Journal Line";
        Register: Record "Item Register";
        Ledger: Record "Item Ledger Entry";
        ValueEntry: Record "Value Entry";
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
        Subject: Text[250];
        PreviousLanguage: Integer;
        Registers: Integer;
        Ledgers: Integer;
        Values: Integer;
    begin
        PostThenKeepLeftover(Batch, Line);
        Subject := Batch."Journal Template Name" + '|' + Batch.Name;
        Registers := Register.Count();
        Ledgers := Ledger.Count();
        Values := ValueEntry.Count();
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Response := DispatchRequest("Message Type ori"::"Inventory.Revaluation.PreviewPost", Subject, Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'PreconditionFailed', ExpectedText, 'batchName');
        Response := DispatchRequest("Message Type ori"::"Inventory.Revaluation.Post", Subject, Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'PreconditionFailed', ExpectedText, 'batchName');
        Request.Add('expectedCount', 1);
        Response := DispatchRequest("Message Type ori"::"Inventory.Revaluation.Post", Subject, Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'PreconditionFailed', ExpectedText, 'batchName');
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual(Registers, Register.Count(), 'No item register.');
        Assert.AreEqual(Ledgers, Ledger.Count(), 'No item ledger entry.');
        Assert.AreEqual(Values, ValueEntry.Count(), 'No value entry.');
        FilterLines(Batch, After);
        Assert.AreEqual(1, After.Count(), 'The blank line stays.');
        After.FindFirst();
        Assert.AreEqual(Line.SystemId, After.SystemId, 'Same blank line.');
        Assert.AreEqual(Line.SystemModifiedAt, After.SystemModifiedAt, 'The blank line is unchanged.');
    end;

    local procedure DispatchRequest(MessageType: Enum "Message Type ori"; Subject: Text[250]; Request: JsonObject; var ResponseText: Text) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ContentType: Text[100];
        Payload: Text;
        MessageId: Guid;
        EmptyTaskId: Guid;
        ResponseTime: Duration;
    begin
        Request.WriteTo(Payload);
        RequestContent.AddText(Payload);
        Dispatcher.EnqueueAndProcess(MessageType, "Message Version ori"::"1.0", Subject, '', 'application/json', RequestContent,
            EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
    end;

    local procedure AssertRefusal(Response: JsonObject; ResponseText: Text; Code: Text; MessagePart: Text; Parameter: Text)
    begin
        Assert.AreEqual(Code, Response.GetText('code'), ResponseText);
        Assert.IsTrue(ResponseText.Contains(MessagePart), ResponseText);
        Assert.AreEqual(Parameter, Response.GetText('parameter'), ResponseText);
    end;

    local procedure CreateProposal(var Item: Record Item; var Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line")
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
    begin
        CreateStock(Item);
        CreateBatch(Batch, Batch."Template Type"::Revaluation);
        CalculationRequest(Request, Item."No.");
        InitArgument(TempArgument, Batch, Request);
        CreateNativeProposal(TempArgument);
        FilterLines(Batch, Line);
        Assert.IsTrue(Line.FindFirst(), 'Native calculation creates the owned proposal.');
        Line.Validate("Inventory Value (Revalued)", 40);
        Line.Modify(true);
    end;

    local procedure CreateStock(var Item: Record Item)
    begin
        CreateStockWithMethod(Item, "Costing Method"::FIFO);
    end;

    local procedure CreateStockWithMethod(var Item: Record Item; Method: Enum "Costing Method")
    var
        TrackingCode: Record "Item Tracking Code";
        GLSetup: Record "General Ledger Setup";
        InventorySetup: Record "Inventory Setup";
        JournalTemplate: Record "Item Journal Template";
        JournalBatch: Record "Item Journal Batch";
        JournalLine: Record "Item Journal Line";
    begin
        GLSetup.Get();
        GLSetup."Journal Templ. Name Mandatory" := false;
        GLSetup."Allow Posting From" := 0D;
        GLSetup."Allow Posting To" := 0D;
        GLSetup.Modify();
        InventorySetup.Get();
        InventorySetup."Automatic Cost Posting" := false;
        InventorySetup."Automatic Cost Adjustment" := InventorySetup."Automatic Cost Adjustment"::Never;
        InventorySetup."Average Cost Period" := InventorySetup."Average Cost Period"::Day;
        InventorySetup."Average Cost Calc. Type" := InventorySetup."Average Cost Calc. Type"::Item;
        InventorySetup.Modify();
        LibraryInventory.CreateItem(Item);
        if Method = Method::Specific then begin
            LibraryInventory.CreateItemTrackingCode(TrackingCode);
            TrackingCode.Validate("SN Specific Tracking", true);
            TrackingCode.Modify(true);
            Item.Validate("Item Tracking Code", TrackingCode.Code);
        end;
        Item.Validate("Costing Method", Method);
        if Method = Method::Standard then
            Item.Validate("Standard Cost", 12);
        Item.Modify(true);
        LibraryInventory.CreateItemJournalTemplate(JournalTemplate);
        LibraryInventory.CreateItemJournalBatch(JournalBatch, JournalTemplate.Name);
        LibraryInventory.CreateItemJournalLine(JournalLine, JournalTemplate.Name, JournalBatch.Name, JournalLine."Entry Type"::"Positive Adjmt.", Item."No.", 2);
        JournalLine.Validate("Posting Date", WorkDate());
        JournalLine.Validate("Unit Amount", 12);
        JournalLine.Modify(true);
        if Method = Method::Specific then
            AssignNativeSerials(JournalLine);
        LibraryInventory.PostItemJournalLine(JournalTemplate.Name, JournalBatch.Name);
        if Method = Method::Average then
            LibraryCosting.AdjustCostItemEntries(Item."No.", '');
    end;

    local procedure AssignNativeSerials(Line: Record "Item Journal Line")
    var
        Source: Record "Tracking Specification";
        TempTracking: Record "Tracking Specification" temporary;
        Reserve: Codeunit "Item Jnl. Line-Reserve";
        TrackingLines: Page "Item Tracking Lines";
        SerialIndex: Integer;
    begin
        Reserve.InitFromItemJnlLine(Source, Line);
        for SerialIndex := 1 to 2 do begin
            TempTracking := Source;
            TempTracking."Entry No." := SerialIndex;
            TempTracking."Quantity (Base)" := 1;
            TempTracking."Serial No." := CopyStr('RV-SERIAL-' + Format(SerialIndex), 1, 50);
            TempTracking.Insert();
        end;
        TrackingLines.SetBlockCommit(true);
        TrackingLines.RegisterItemTrackingLines(Source, WorkDate(), TempTracking);
    end;

    local procedure CreateBatch(var Batch: Record "Item Journal Batch"; JournalType: Enum "Item Journal Template Type")
    var
        JournalTemplate: Record "Item Journal Template";
    begin
        LibraryInventory.CreateItemJournalTemplateByType(JournalTemplate, JournalType);
        LibraryInventory.CreateItemJournalBatch(Batch, JournalTemplate.Name);
    end;

    local procedure FilterLines(Batch: Record "Item Journal Batch"; var Line: Record "Item Journal Line")
    begin
        Line.Reset();
        Line.SetRange("Journal Template Name", Batch."Journal Template Name");
        Line.SetRange("Journal Batch Name", Batch.Name);
    end;

    local procedure CalculationRequest(var Request: JsonObject; ItemNo: Code[20])
    begin
        Request.Add('itemNo', ItemNo);
        Request.Add('postingDate', Format(WorkDate(), 0, 9));
        Request.Add('documentNo', 'OWNED-REVAL');
    end;

    local procedure InitArgument(var TempArgument: Record "Message Argument ori" temporary; Batch: Record "Item Journal Batch"; Request: JsonObject)
    begin
        Clear(TempArgument);
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Subject := Batch."Journal Template Name" + '|' + Batch.Name;
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);
    end;
    local procedure CreateNativeProposal(var Argument: Record "Message Argument ori")
    var
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Item: Record Item;
        CalculateValue: Report "Calculate Inventory Value";
        Request: JsonObject;
        Token: JsonToken;
        Parts: List of [Text];
        CalculatePer: Enum "Inventory Value Calc. Per";
    begin
        Parts := Argument.Subject.Split('|');
        Batch.Get(Parts.Get(1), Parts.Get(2));
        Request := Argument.GetRequestJson();
        Request.Get('itemNo', Token);
        Item.SetRange("No.", Token.AsValue().AsText());
        CalculatePer := "Inventory Value Calc. Per"::"Item Ledger Entry";
        if Request.Get('calculatePer', Token) then
            if Token.AsValue().AsText() = 'Item' then
                CalculatePer := "Inventory Value Calc. Per"::Item;
        Line."Journal Template Name" := Batch."Journal Template Name";
        Line."Journal Batch Name" := Batch.Name;
        CalculateValue.SetItemJnlLine(Line);
        CalculateValue.SetParameters(WorkDate(), 'REVAL-TEST', false, CalculatePer, false, false, false, "Inventory Value Calc. Base"::" ", false);
        CalculateValue.SetTableView(Item);
        CalculateValue.UseRequestPage(false);
        CalculateValue.Run();
    end;

    local procedure InitializeLanguage()
    begin
        // A failed test skips its own restore, so every test starts in the language of the test session.
        if SessionLanguageId = 0 then
            SessionLanguageId := GlobalLanguage();
        GlobalLanguage(SessionLanguageId);
    end;
}
