namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Costing;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Location;
using Microsoft.Inventory.Setup;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>Issue 34: Reclassification Check validates lines natively; Post and Preview accept lineSystemIds and Post returns the item register.</summary>
codeunit 96925 "Reclass Journal Tests ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryWarehouse: Codeunit "Library - Warehouse";
        Helper: Codeunit "Assembly Order Test Helper";
        NoLinesTok: Label 'Reclassification batch %1 %2 has no lines.', Locked = true;

    /// <summary>Check ValidBatch 1033 IsReady.</summary>
    [Test]
    procedure Scenario_AC34_Check_ValidBatch_1033_IsReady()
    begin
        VerifyCheck(1033, false, false);
    end;

    /// <summary>Check ValidBatch 1039 IsReady.</summary>
    [Test]
    procedure Scenario_AC34_Check_ValidBatch_1039_IsReady()
    begin
        VerifyCheck(1039, false, false);
    end;

    /// <summary>Check BlockedItemLine IsNotReady.</summary>
    [Test]
    procedure Scenario_AC34_Check_BlockedItemLine_IsNotReady()
    begin
        VerifyCheck(1033, true, false);
    end;

    /// <summary>Check SubsetSkipsInvalidLine.</summary>
    [Test]
    procedure Scenario_AC34_Check_SubsetSkipsInvalidLine()
    begin
        VerifyCheck(1033, true, true);
    end;

    /// <summary>Post Subset PostsOnlySelectedLine 1033.</summary>
    [Test]
    procedure Scenario_AC34_Post_Subset_PostsOnlySelectedLine_1033()
    begin
        VerifyPost(1033);
    end;

    /// <summary>Post Subset PostsOnlySelectedLine 1039.</summary>
    [Test]
    procedure Scenario_AC34_Post_Subset_PostsOnlySelectedLine_1039()
    begin
        VerifyPost(1039);
    end;

    /// <summary>Post ForeignLineSystemId IsRefused.</summary>
    [Test]
    procedure Scenario_AC34_Post_ForeignLineSystemId_IsRefused()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        OtherBatch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        OtherLine: Record "Item Journal Line";
        Location: Record Location;
        Entries: Record "Item Ledger Entry";
        Ids: JsonArray;
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        BeforeEntries: Integer;
    begin
        // [GIVEN] A line that belongs to another batch.
        EnableDomain();
        CreateStock(Item);
        CreateBatch(Batch);
        CreateBatch(OtherBatch);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        CreateLine(Line, Batch, Item, Location, 1);
        CreateLine(OtherLine, OtherBatch, Item, Location, 1);
        Ids.Add(Format(OtherLine.SystemId, 0, 4));
        Request.Add('journalTemplateName', Batch."Journal Template Name");
        Request.Add('journalBatchName', Batch.Name);
        Request.Add('lineSystemIds', Ids);
        Request.Add('expectedCount', 1);
        BeforeEntries := Entries.Count();
        Commit();
        // [WHEN] Posting with the foreign SystemId.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reclassification.Post", Request, Response);
        // [THEN] The request is refused and nothing is posted.
        Assert.IsTrue(Response.Get('code', Token), 'Refusal is coded.');
        Assert.AreEqual('InvalidParameter', Token.AsValue().AsText(), 'Foreign line id code.');
        Assert.AreEqual(BeforeEntries, Entries.Count(), 'Nothing is posted.');
    end;

    /// <summary>Post ItemTemplate IsRefusedAsPreconditionFailed.</summary>
    [Test]
    procedure Scenario_AC34_Post_ItemTemplate_IsRefusedAsPreconditionFailed()
    var
        Batch: Record "Item Journal Batch";
        JournalTemplate: Record "Item Journal Template";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        EnableDomain();
        LibraryInventory.CreateItemJournalTemplateByType(JournalTemplate, "Item Journal Template Type"::Item);
        LibraryInventory.CreateItemJournalBatch(Batch, JournalTemplate.Name);
        Request.Add('journalTemplateName', Batch."Journal Template Name");
        Request.Add('journalBatchName', Batch.Name);
        Request.Add('expectedCount', 1);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reclassification.Post", Request, Response);
        Assert.IsTrue(Response.Get('code', Token), 'Refusal is coded.');
        Assert.AreEqual('PreconditionFailed', Token.AsValue().AsText(), 'Only Transfer templates post.');
    end;

    /// <summary>PreviewAndPost TemplateNameAndBatchNameAliases AreAccepted.</summary>
    [Test]
    procedure Scenario_AC34_PreviewAndPost_TemplateNameAndBatchNameAliases_AreAccepted()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Location: Record Location;
        Entries: Record "Item Ledger Entry";
        Register: Record "Item Register";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        ResponseText: Text;
    begin
        // [GIVEN] A reclassification batch addressed with templateName and batchName, the aliases the contract declares.
        EnableDomain();
        CreateStock(Item);
        CreateBatch(Batch);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        CreateLine(Line, Batch, Item, Location, 1);
        Request.Add('templateName', Batch."Journal Template Name");
        Request.Add('batchName', Batch.Name);
        Commit();
        // [WHEN] Previewing and then posting.
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reclassification.PreviewPost", Request, Response);
        Response.WriteTo(ResponseText);
        // [THEN] The preview does not refuse and the line is still in the journal.
        Assert.IsFalse(Response.Contains('code'), ResponseText);
        Assert.IsTrue(Line.Get(Line."Journal Template Name", Line."Journal Batch Name", Line."Line No."), 'Preview leaves the line.');
        Clear(Response);
        Request.Add('expectedCount', 1);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reclassification.Post", Request, Response);
        Response.WriteTo(ResponseText);
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), ResponseText);
        Response.Get('postedLineCount', Token);
        Assert.AreEqual(1, Token.AsValue().AsInteger(), 'The aliased batch is posted.');
        Response.Get('itemRegisterNo', Token);
        Assert.IsTrue(Register.Get(Token.AsValue().AsInteger()), 'The item register exists.');
        Entries.SetRange("Item No.", Item."No.");
        Entries.SetRange("Entry Type", Entries."Entry Type"::Transfer);
        Assert.IsFalse(Entries.IsEmpty(), 'Item ledger entries of type Transfer are written.');
    end;

    /// <summary>Check CanonicalNamesWinOverAliases.</summary>
    [Test]
    procedure Scenario_AC34_Check_CanonicalNamesWinOverAliases()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Location: Record Location;
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // Story #34 AC34 | Time: WorkDate for stock | Risk: alias resolution selects a different batch.
        EnableDomain();
        CreateStock(Item);
        CreateBatch(Batch);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        CreateLine(Line, Batch, Item, Location, 1);
        Request.Add('templateName', Batch."Journal Template Name");
        Request.Add('batchName', Batch.Name);
        Request.Add('journalTemplateName', 'XUNKNOWN');
        Request.Add('journalBatchName', 'XUNKNOWN');
        Commit();
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reclassification.Check", Request, Response);
        Assert.IsTrue(Response.Get('validationResult', Token), 'The canonical batch is checked.');
        Assert.AreEqual('Ready', Token.AsValue().AsText(), 'Unused aliases do not change the selection.');
        Assert.IsTrue(Response.Get('messageType', Token), 'The released response key remains.');
        Assert.AreEqual('Inventory.Reclassification.Check', Token.AsValue().AsText(), 'The released message type value remains.');
    end;

    /// <summary>PreviewPost JournalNamesWinOverAliases.</summary>
    [Test]
    procedure Scenario_AC34_PreviewPost_JournalNamesWinOverAliases()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Location: Record Location;
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // Story #34 AC34 | Time: WorkDate for stock | Risk: alias resolution selects a different batch.
        EnableDomain();
        CreateStock(Item);
        CreateBatch(Batch);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        CreateLine(Line, Batch, Item, Location, 1);
        Request.Add('journalTemplateName', Batch."Journal Template Name");
        Request.Add('journalBatchName', Batch.Name);
        Request.Add('templateName', 'XUNKNOWN');
        Request.Add('batchName', 'XUNKNOWN');
        Commit();
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reclassification.PreviewPost", Request, Response);
        Assert.IsTrue(Response.Get('rollback', Token), 'The canonical batch is previewed.');
        Assert.IsTrue(Token.AsValue().AsBoolean(), 'Native preview rolled back.');
        Assert.IsTrue(Line.Get(Line."Journal Template Name", Line."Journal Batch Name", Line."Line No."), 'Preview leaves its source.');
        Request.Add('expectedCount', 1);
        Clear(Response);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reclassification.Post", Request, Response);
        Assert.IsTrue(Response.Get('postedLineCount', Token), 'The canonical batch is posted.');
        Assert.AreEqual(1, Token.AsValue().AsInteger(), 'One selected line posted.');
        // Standard whole-batch posting leaves one blank placeholder line at the first line number; the posted content must be gone.
        if Line.Get(Line."Journal Template Name", Line."Journal Batch Name", Line."Line No.") then
            Assert.AreEqual('', Line."Item No.", 'Posted source leaves the journal.');
    end;

    /// <summary>Post NonTransferEntry IsRefused.</summary>
    [Test]
    procedure Scenario_AC34_Post_NonTransferEntry_IsRefused()
    begin
        VerifyWrongEntryType("Message Type ori"::"Inventory.Reclassification.Post");
    end;

    /// <summary>Preview NonTransferEntry IsRefused.</summary>
    [Test]
    procedure Scenario_AC34_Preview_NonTransferEntry_IsRefused()
    begin
        VerifyWrongEntryType("Message Type ori"::"Inventory.Reclassification.PreviewPost");
    end;

    /// <summary>CountHelp StatesBatchOperationInBothLanguages.</summary>
    [Test]
    procedure Scenario_AC34_CountHelp_StatesBatchOperationInBothLanguages()
    var
        Contract: Interface "Msg Contract ori";
        Effect: JsonObject;
        Parameters: JsonArray;
        Parameter: JsonToken;
        Token: JsonToken;
        Found: Boolean;
        LanguageId: Integer;
        PreviousLanguage: Integer;
    begin
        // Story #34 AC34 | Time: none | Risk: count guidance disagrees with the fixed confirmation count.
        Contract := "Message Type ori"::"Inventory.Reclassification.Post";
        PreviousLanguage := GlobalLanguage();
        for LanguageId := 1033 to 1039 do
            if LanguageId in [1033, 1039] then begin
                GlobalLanguage(LanguageId);
                Clear(Effect);
                Contract.GetEffect(Effect);
                Effect.Get('changes', Token);
                Assert.IsTrue(Token.AsValue().AsText().Contains('expectedCount'), 'Effect names the confirmation count.');
                Assert.IsTrue(Token.AsValue().AsText().Contains('1'), 'The batch operation count is one.');
                Clear(Parameters);
                Contract.GetParameters(Parameters);
                Found := false;
                foreach Parameter in Parameters do begin
                    Parameter.AsObject().Get('name', Token);
                    if Token.AsValue().AsText() = 'expectedCount' then begin
                        Parameter.AsObject().Get('description', Token);
                        Assert.IsTrue(Token.AsValue().AsText().Contains('expectedCount'), 'Parameter states its count unit.');
                        Assert.IsTrue(Token.AsValue().AsText().Contains('1'), 'Parameter states the fixed count.');
                        Found := true;
                    end;
                end;
                // Foundation without the confirmation protocol advertises no expectedCount; the declaration follows the deployed protocol.
                Assert.AreEqual(Enum::"Bifrost Error Code ori".Names().Contains('ConfirmationRequired'), Found, 'Post declares expectedCount with its specific unit exactly when Foundation supports confirmation.');
            end;
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure VerifyWrongEntryType(MessageType: Enum "Message Type ori")
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Location: Record Location;
        Entries: Record "Item Ledger Entry";
        Values: Record "Value Entry";
        GLEntries: Record "G/L Entry";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        BeforeEntries: Integer;
        BeforeValues: Integer;
        BeforeGLEntries: Integer;
    begin
        // Story #34 AC34 | Time: WorkDate for stock | Risk: adjustment entries posted through a Transfer batch.
        EnableDomain();
        CreateStock(Item);
        CreateBatch(Batch);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        CreateLine(Line, Batch, Item, Location, 1);
        Line."Entry Type" := Line."Entry Type"::"Positive Adjmt.";
        Line.Modify(false);
        Request.Add('templateName', Batch."Journal Template Name");
        Request.Add('batchName', Batch.Name);
        if MessageType = "Message Type ori"::"Inventory.Reclassification.Post" then
            Request.Add('expectedCount', 1);
        BeforeEntries := Entries.Count();
        BeforeValues := Values.Count();
        BeforeGLEntries := GLEntries.Count();
        Commit();
        Helper.ProcessMessage(MessageType, Request, Response);
        Assert.IsTrue(Response.Get('status', Token), 'Refusal has a status.');
        Assert.AreEqual('Error', Token.AsValue().AsText(), 'A Transfer template cannot post an adjustment entry.');
        Assert.AreEqual(BeforeEntries, Entries.Count(), 'Item ledger is unchanged.');
        Assert.AreEqual(BeforeValues, Values.Count(), 'Value ledger is unchanged.');
        Assert.AreEqual(BeforeGLEntries, GLEntries.Count(), 'General ledger is unchanged.');
        Assert.IsTrue(Line.Get(Line."Journal Template Name", Line."Journal Batch Name", Line."Line No."), 'Refused source line remains.');
    end;

    local procedure VerifyCheck(LanguageId: Integer; WithBlockedLine: Boolean; Subset: Boolean)
    var
        Item: Record Item;
        BlockedItem: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        BadLine: Record "Item Journal Line";
        Location: Record Location;
        Ids: JsonArray;
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        PreviousLanguage: Integer;
        ResponseText: Text;
    begin
        EnableDomain();
        CreateStock(Item);
        CreateBatch(Batch);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        CreateLine(Line, Batch, Item, Location, 1);
        if WithBlockedLine then begin
            CreateStock(BlockedItem);
            CreateLine(BadLine, Batch, BlockedItem, Location, 1);
            BlockedItem.Find();
            BlockedItem.Blocked := true;
            BlockedItem.Modify();
        end;
        Request.Add('templateName', Batch."Journal Template Name");
        Request.Add('batchName', Batch.Name);
        if Subset then begin
            Ids.Add(Format(Line.SystemId, 0, 4));
            Request.Add('lineSystemIds', Ids);
        end;
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reclassification.Check", Request, Response);
        GlobalLanguage(PreviousLanguage);
        Response.WriteTo(ResponseText);
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), ResponseText);
        Response.Get('validationResult', Token);
        if WithBlockedLine and not Subset then begin
            Assert.AreEqual('NotReady', Token.AsValue().AsText(), ResponseText);
            Response.Get('errorCount', Token);
            Assert.IsTrue(Token.AsValue().AsInteger() > 0, 'The blocked item is reported.');
            Response.Get('lineCount', Token);
            Assert.AreEqual(2, Token.AsValue().AsInteger(), 'Both lines are checked.');
        end else begin
            Assert.AreEqual('Ready', Token.AsValue().AsText(), ResponseText);
            Response.Get('lineCount', Token);
            Assert.AreEqual(1, Token.AsValue().AsInteger(), 'Only the valid line is checked.');
            Response.Get('postedLineCount', Token);
            Assert.AreEqual(1, Token.AsValue().AsInteger(), 'Compatibility count equals lineCount.');
        end;
    end;

    local procedure VerifyPost(LanguageId: Integer)
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        SecondLine: Record "Item Journal Line";
        Location: Record Location;
        Entries: Record "Item Ledger Entry";
        Register: Record "Item Register";
        Ids: JsonArray;
        Request: JsonObject;
        PreviewRequest: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        PreviousLanguage: Integer;
        ResponseText: Text;
        ReturnedId: Text;
    begin
        EnableDomain();
        CreateStock(Item);
        CreateBatch(Batch);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        CreateLine(Line, Batch, Item, Location, 2);
        CreateLine(SecondLine, Batch, Item, Location, 1);
        // Story #340 AC2/AC3: an id with braces is accepted and the answer has none.
        Ids.Add(Format(Line.SystemId));
        PreviewRequest.Add('journalTemplateName', Batch."Journal Template Name");
        PreviewRequest.Add('journalBatchName', Batch.Name);
        PreviewRequest.Add('lineSystemIds', Ids);
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reclassification.PreviewPost", PreviewRequest, Response);
        Response.WriteTo(ResponseText);
        Assert.AreEqual('Success', Response.GetText('status'), ResponseText);
        Response.Get('lines', Token);
        Token.AsArray().Get(0, Token);
        ReturnedId := Token.AsObject().GetText('systemId');
        Assert.AreEqual(Format(Line.SystemId, 0, 4), ReturnedId, ResponseText);

        // The returned id can be sent back.
        Clear(Ids);
        Ids.Add(ReturnedId);
        Request.Add('journalTemplateName', Batch."Journal Template Name");
        Request.Add('journalBatchName', Batch.Name);
        Request.Add('lineSystemIds', Ids);
        Request.Add('expectedCount', 1);
        Commit();
        Helper.ProcessMessage("Message Type ori"::"Inventory.Reclassification.Post", Request, Response);
        GlobalLanguage(PreviousLanguage);
        Response.WriteTo(ResponseText);
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), ResponseText);
        Response.Get('postedLineCount', Token);
        Assert.AreEqual(1, Token.AsValue().AsInteger(), 'Only the selected line is posted.');
        Response.Get('itemRegisterNo', Token);
        Assert.IsTrue(Register.Get(Token.AsValue().AsInteger()), 'The item register exists.');
        Response.Get('result', Token);
        Assert.AreEqual(1, Token.AsArray().Count(), 'One result per posted line.');
        Token.AsArray().Get(0, Token);
        Assert.AreEqual(ReturnedId, Token.AsObject().GetText('systemId'), ResponseText);
        Assert.IsTrue(Response.Contains('journalBatchName'), 'Earlier response key is kept.');
        Entries.SetRange("Item No.", Item."No.");
        Entries.SetRange("Entry Type", Entries."Entry Type"::Transfer);
        Assert.IsFalse(Entries.IsEmpty(), 'Item ledger entries of type Transfer are written.');
        Assert.IsFalse(Line.Get(Line."Journal Template Name", Line."Journal Batch Name", Line."Line No."), 'Posted line leaves the journal.');
        Assert.IsTrue(SecondLine.Get(SecondLine."Journal Template Name", SecondLine."Journal Batch Name", SecondLine."Line No."), 'Unselected line remains.');
    end;

    /// <summary>Issue 354 AC2, AC3, AC4: the repeated posting is refused as an empty batch and writes nothing.</summary>
    [Test]
    procedure Issue354_Reclass_RepeatPost_RefusesEmptyBatch_1033()
    begin
        VerifyRepeatedPost(1033, 'Reclassification batch %1 %2 has no lines.');
    end;

    /// <summary>Issue 354 AC2: the refusal in Icelandic.</summary>
    [Test]
    procedure Issue354_Reclass_RepeatPost_RefusesEmptyBatch_1039()
    begin
        VerifyRepeatedPost(1039, 'Endurflokkunarkeyrsla %1 %2 hefur engar línur.');
    end;

    /// <summary>Issue 354: a selection of the leftover line only is refused; a mixed batch posts as before.</summary>
    [Test]
    procedure Issue354_Reclass_LeftoverSelection_Refused_MixedBatchPosts()
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Blank: Record "Item Journal Line";
        Location: Record Location;
        Ids: JsonArray;
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        EnableDomain();
        CreateStock(Item);
        CreateBatch(Batch);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        CreateLine(Line, Batch, Item, Location, 1);
        Blank."Journal Template Name" := Batch."Journal Template Name";
        Blank."Journal Batch Name" := Batch.Name;
        Blank."Line No." := Line."Line No." + 10000;
        Blank."Entry Type" := Blank."Entry Type"::Transfer;
        Blank.Insert(false);
        Request.Add('journalTemplateName', Batch."Journal Template Name");
        Request.Add('journalBatchName', Batch.Name);
        Ids.Add(Format(Blank.SystemId, 0, 4));
        Request.Add('lineSystemIds', Ids);
        Commit();
        Response := DispatchRequest("Message Type ori"::"Inventory.Reclassification.PreviewPost", '', Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'PreconditionFailed', StrSubstNo(NoLinesTok, Batch."Journal Template Name", Batch.Name), 'journalBatchName');
        Request.Add('expectedCount', 1);
        Response := DispatchRequest("Message Type ori"::"Inventory.Reclassification.Post", '', Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'PreconditionFailed', StrSubstNo(NoLinesTok, Batch."Journal Template Name", Batch.Name), 'journalBatchName');
        // A batch that mixes a real line and a leftover line is not an empty batch.
        Request.Remove('lineSystemIds');
        Clear(Ids);
        Ids.Add(Format(Line.SystemId, 0, 4));
        Request.Add('lineSystemIds', Ids);
        Response := DispatchRequest("Message Type ori"::"Inventory.Reclassification.Post", '', Request, ResponseText);
        Assert.AreEqual('Success', Response.GetText('status'), ResponseText);
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>Issue 354 AC6: a batch without any line answers as before.</summary>
    [Test]
    procedure Issue354_Reclass_EmptyBatch_AnswersAsBefore()
    var
        Batch: Record "Item Journal Batch";
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        EnableDomain();
        CreateBatch(Batch);
        Request.Add('journalTemplateName', Batch."Journal Template Name");
        Request.Add('journalBatchName', Batch.Name);
        Request.Add('expectedCount', 1);
        Commit();
        Response := DispatchRequest("Message Type ori"::"Inventory.Reclassification.Post", '', Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'PreconditionFailed', StrSubstNo(NoLinesTok, Batch."Journal Template Name", Batch.Name), 'journalBatchName');
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure VerifyRepeatedPost(LanguageId: Integer; ExpectedFormat: Text)
    var
        Item: Record Item;
        Batch: Record "Item Journal Batch";
        Line: Record "Item Journal Line";
        Before: Record "Item Journal Line";
        Location: Record Location;
        Register: Record "Item Register";
        Ledger: Record "Item Ledger Entry";
        ValueEntry: Record "Value Entry";
        Request: JsonObject;
        Response: JsonObject;
        ResponseText: Text;
        ExpectedText: Text;
        PreviousLanguage: Integer;
        Registers: Integer;
        Ledgers: Integer;
        Values: Integer;
        LinesBefore: Integer;
    begin
        EnableDomain();
        CreateStock(Item);
        CreateBatch(Batch);
        LibraryWarehouse.CreateLocationWMS(Location, false, false, false, false, false);
        CreateLine(Line, Batch, Item, Location, 1);
        Request.Add('journalTemplateName', Batch."Journal Template Name");
        Request.Add('journalBatchName', Batch.Name);
        Request.Add('expectedCount', 1);
        Commit();
        Response := DispatchRequest("Message Type ori"::"Inventory.Reclassification.Post", '', Request, ResponseText);
        Assert.AreEqual('Success', Response.GetText('status'), ResponseText);
        Before.SetRange("Journal Template Name", Batch."Journal Template Name");
        Before.SetRange("Journal Batch Name", Batch.Name);
        LinesBefore := Before.Count();
        Assert.AreEqual(1, LinesBefore, 'Posting leaves one blank line.');
        Before.FindFirst();
        Registers := Register.Count();
        Ledgers := Ledger.Count();
        Values := ValueEntry.Count();
        ExpectedText := StrSubstNo(ExpectedFormat, Batch."Journal Template Name", Batch.Name);
        Commit();
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Response := DispatchRequest("Message Type ori"::"Inventory.Reclassification.Post", '', Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'PreconditionFailed', ExpectedText, 'journalBatchName');
        Request.Remove('expectedCount');
        Response := DispatchRequest("Message Type ori"::"Inventory.Reclassification.Post", '', Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'PreconditionFailed', ExpectedText, 'journalBatchName');
        Response := DispatchRequest("Message Type ori"::"Inventory.Reclassification.PreviewPost", '', Request, ResponseText);
        AssertRefusal(Response, ResponseText, 'PreconditionFailed', ExpectedText, 'journalBatchName');
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual(Registers, Register.Count(), 'No item register.');
        Assert.AreEqual(Ledgers, Ledger.Count(), 'No item ledger entry.');
        Assert.AreEqual(Values, ValueEntry.Count(), 'No value entry.');
        Line.SetRange("Journal Template Name", Batch."Journal Template Name");
        Line.SetRange("Journal Batch Name", Batch.Name);
        Assert.AreEqual(LinesBefore, Line.Count(), 'The blank line stays.');
        Line.FindFirst();
        Assert.AreEqual(Before.SystemModifiedAt, Line.SystemModifiedAt, 'The blank line is unchanged.');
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

    local procedure EnableDomain()
    var
        Setup: Record "Inventory Setup ori";
    begin
        Setup.InsertIfNotExists();
        Setup.Get();
        Setup.Reclassification := true;
        Setup.Modify(true);
    end;

    local procedure CreateBatch(var Batch: Record "Item Journal Batch")
    var
        JournalTemplate: Record "Item Journal Template";
    begin
        LibraryInventory.CreateItemJournalTemplateByType(JournalTemplate, "Item Journal Template Type"::Transfer);
        LibraryInventory.CreateItemJournalBatch(Batch, JournalTemplate.Name);
    end;

    local procedure CreateLine(var Line: Record "Item Journal Line"; Batch: Record "Item Journal Batch"; Item: Record Item; Location: Record Location; Quantity: Decimal)
    begin
        LibraryInventory.CreateItemJournalLine(Line, Batch."Journal Template Name", Batch.Name, Line."Entry Type"::Transfer, Item."No.", Quantity);
        Line.Validate("New Location Code", Location.Code);
        Line.Modify(true);
    end;

    local procedure CreateStock(var Item: Record Item)
    var
        JournalTemplate: Record "Item Journal Template";
        JournalBatch: Record "Item Journal Batch";
        JournalLine: Record "Item Journal Line";
    begin
        Clear(Item);
        RemoveOrphanPostValueEntryToGL();
        LibraryInventory.CreateItem(Item);
        LibraryInventory.CreateItemJournalTemplate(JournalTemplate);
        LibraryInventory.CreateItemJournalBatch(JournalBatch, JournalTemplate.Name);
        LibraryInventory.CreateItemJournalLine(JournalLine, JournalTemplate.Name, JournalBatch.Name, JournalLine."Entry Type"::"Positive Adjmt.", Item."No.", 10);
        JournalLine.Validate("Posting Date", WorkDate());
        JournalLine.Validate("Unit Amount", 12);
        JournalLine.Modify(true);
        LibraryInventory.PostItemJournalLine(JournalTemplate.Name, JournalBatch.Name);
    end;

    /// <summary>Rerun safety (#246): earlier committed runs can leave Post Value Entry to G/L rows whose Value Entry was rolled back; posting would then reuse that entry number and fail with a duplicate key. Remove only rows with no Value Entry behind them.</summary>
    local procedure RemoveOrphanPostValueEntryToGL()
    var
        PostValueEntryToGL: Record "Post Value Entry to G/L";
        ValueEntry: Record "Value Entry";
        LastValueEntryNo: Integer;
    begin
        if ValueEntry.FindLast() then
            LastValueEntryNo := ValueEntry."Entry No.";
        PostValueEntryToGL.SetFilter("Value Entry No.", '>%1', LastValueEntryNo);
        if not PostValueEntryToGL.IsEmpty() then
            PostValueEntryToGL.DeleteAll(false);
    end;
}
