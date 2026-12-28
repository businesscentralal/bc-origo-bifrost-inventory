namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.Globalization;
using System.TestLibraries.Utilities;

/// <summary>
/// A permission refusal names the missing permission set in expected and says what to ask for in nextStep (#368).
/// Only sets that an administrator can assign are named. Every test reads the answer in English and in Icelandic.
/// </summary>
codeunit 97935 "Inv. Perm. Next Step Tests"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        ReadSetTok: Label 'BIFROST Read ori', Locked = true;
        WriteSetTok: Label 'BIFROST Full ori', Locked = true;
        PostSetTok: Label 'BIFROST InvPost ori', Locked = true;
        ReadEnTok: Label 'Ask your administrator for the permission set BIFROST Read ori and for a Business Central permission set that can read the table %1.', Locked = true;
        ReadIsTok: Label 'Biddu kerfisstjóra um heimildasafnið BIFROST Read ori og um Business Central heimildasafn sem getur lesið töfluna %1.', Locked = true;
        WriteEnTok: Label 'Ask your administrator for the permission set BIFROST Full ori and for a Business Central permission set that can change the table %1.', Locked = true;
        WriteIsTok: Label 'Biddu kerfisstjóra um heimildasafnið BIFROST Full ori og um Business Central heimildasafn sem getur breytt töflunni %1.', Locked = true;
        PostEnTok: Label 'Ask your administrator for the permission set BIFROST InvPost ori.', Locked = true;
        PostIsTok: Label 'Biddu kerfisstjóra um heimildasafnið BIFROST InvPost ori.', Locked = true;

    /// <summary>A caller with the Bifrost read set who cannot read the table gets the read set and the table name.</summary>
    [Test]
    procedure Read_NoTableRead_NamesReadSetAndTable()
    var
        AssemblyHeader: Record "Assembly Header";
    begin
        LowerPermissions.PushPermissionSetWithoutDefaults(ReadSetTok);
        Assert.IsFalse(AssemblyHeader.ReadPermission(), 'The caller lacks read on Assembly Header.');
        AssertRefusal("Message Type ori"::"Inventory.AssemblyOrder.Statistics", ReadSetTok, ReadEnTok, ReadIsTok);
    end;

    /// <summary>A caller with the Bifrost write set who can only read the table gets the write set and the table name.</summary>
    [Test]
    procedure Write_OnlyTableRead_NamesWriteSetAndTable()
    var
        AssemblyHeader: Record "Assembly Header";
    begin
        LowerPermissions.PushPermissionSetWithoutDefaults(WriteSetTok);
        LowerPermissions.AddPermissionSet('Inv Refuse Read');
        Assert.IsTrue(AssemblyHeader.ReadPermission(), 'The caller has read on Assembly Header.');
        Assert.IsFalse(AssemblyHeader.WritePermission(), 'The caller lacks write on Assembly Header.');
        AssertRefusal("Message Type ori"::"Inventory.AssemblyOrder.Create", WriteSetTok, WriteEnTok, WriteIsTok);
    end;

    /// <summary>A caller who can create the order but not post it gets the posting set only.</summary>
    [Test]
    procedure Post_WriteWithoutPosting_NamesPostingSet()
    var
        AssemblyHeader: Record "Assembly Header";
    begin
        LowerPermissions.PushPermissionSetWithoutDefaults(WriteSetTok);
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        Assert.IsTrue(AssemblyHeader.WritePermission(), 'The caller has write on Assembly Header.');
        AssertRefusal("Message Type ori"::"Inventory.AssemblyOrder.Post", PostSetTok, PostEnTok, PostIsTok);
    end;

    /// <summary>A caller without the write right and without the posting right gets the posting set, because posting is checked first.</summary>
    [Test]
    procedure Post_NoWriteNoPosting_NamesPostingSet()
    var
        AssemblyHeader: Record "Assembly Header";
    begin
        LowerPermissions.PushPermissionSetWithoutDefaults(WriteSetTok);
        Assert.IsFalse(AssemblyHeader.WritePermission(), 'The caller lacks write on Assembly Header.');
        // Post asks the gate for posting only; AdjustCost.Run asks for both rights in one check.
        AssertRefusal("Message Type ori"::"Inventory.AssemblyOrder.Post", PostSetTok, PostEnTok, PostIsTok);
        AssertRefusal("Message Type ori"::"Inventory.AdjustCost.Run", PostSetTok, PostEnTok, PostIsTok);
    end;

    /// <summary>The undo type checks writing before posting, so the answer names the set for the check that failed.</summary>
    [Test]
    procedure UndoPost_ChecksWriteThenPosting_NamesTheFailedCheck()
    begin
        LowerPermissions.PushPermissionSetWithoutDefaults(WriteSetTok);
        AssertExpected("Message Type ori"::"Inventory.Assembly.UndoPost", WriteSetTok);
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        AssertRefusal("Message Type ori"::"Inventory.Assembly.UndoPost", PostSetTok, PostEnTok, PostIsTok);
    end;

    /// <summary>The refusal ends when the caller gets the rights that nextStep asks for.</summary>
    [Test]
    procedure Refusal_NamedSetsAdded_GateOpens()
    var
        TempArgument: Record "Message Argument ori" temporary;
        DomainGate: Codeunit "Inventory Domain Gate ori";
    begin
        LowerPermissions.PushPermissionSetWithoutDefaults(WriteSetTok);
        InitArgument(TempArgument);
        Assert.IsFalse(DomainGate.AssertEnabled(TempArgument, "Inventory Domain ori"::Assembly, Database::"Assembly Header", true, false), 'Writing is refused.');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        Assert.IsTrue(DomainGate.AssertEnabled(TempArgument, "Inventory Domain ori"::Assembly, Database::"Assembly Header", true, false), 'Writing is allowed with the table right.');
        Assert.IsFalse(DomainGate.AssertEnabled(TempArgument, "Inventory Domain ori"::Assembly, Database::"Assembly Header", false, true), 'Posting is refused.');
        LowerPermissions.AddPermissionSet(PostSetTok);
        Assert.IsTrue(DomainGate.AssertEnabled(TempArgument, "Inventory Domain ori"::Assembly, Database::"Assembly Header", false, true), 'Posting is allowed with the posting set.');
    end;

    /// <summary>A chat user without Inventory rights: create names the write set and post names the posting set.</summary>
    [Test]
    procedure McpTool_ApiAndChat_NamesMissingSet()
    begin
        AssertToolRefusal('BIFROST API ori', 'Inventory.AssemblyOrder.Create', CreateRequest(), WriteSetTok, WriteEnTok, WriteIsTok);
        AssertToolRefusal('BIFROST API ori', 'Inventory.AssemblyOrder.Post', PostRequest(), PostSetTok, PostEnTok, PostIsTok);
    end;

    /// <summary>A chat user with the write set but without the posting set: post names the posting set.</summary>
    [Test]
    procedure McpTool_FullAndChat_PostNamesPostingSet()
    begin
        AssertToolRefusal(WriteSetTok, 'Inventory.AssemblyOrder.Post', PostRequest(), PostSetTok, PostEnTok, PostIsTok);
    end;

    /// <summary>Read types with their own permission check name the assignable read set, not its extension BIFROST InvRead ori.</summary>
    [Test]
    procedure OwnCheck_ReadTypes_NameReadSet()
    begin
        LowerPermissions.PushPermissionSetWithoutDefaults(WriteSetTok);
        AssertExpected("Message Type ori"::"Inventory.AssemblyBOM.Get", ReadSetTok);
        AssertExpected("Message Type ori"::"Inventory.AssemblyToOrder.Get", ReadSetTok);
        AssertExpected("Message Type ori"::"Inventory.AvailabilityByPeriod.Get", ReadSetTok);
        AssertExpected("Message Type ori"::"Inventory.AvailableToPromise.Get", ReadSetTok);
        AssertExpected("Message Type ori"::"Inventory.ItemCategory.Get", ReadSetTok);
        AssertExpected("Message Type ori"::"Inventory.ItemCharge.Get", ReadSetTok);
        AssertExpected("Message Type ori"::"Inventory.ItemReference.Resolve", ReadSetTok);
        AssertExpected("Message Type ori"::"Inventory.ItemUnitOfMeasure.Get", ReadSetTok);
        AssertExpected("Message Type ori"::"Inventory.ItemVariant.Get", ReadSetTok);
        AssertExpected("Message Type ori"::"Inventory.OrderTracking.Get", ReadSetTok);
    end;

    /// <summary>Write types with their own permission check name the assignable write set, not its extension BIFROST InvWrite ori.</summary>
    [Test]
    procedure OwnCheck_WriteTypes_NameWriteSet()
    begin
        LowerPermissions.PushPermissionSetWithoutDefaults(WriteSetTok);
        AssertExpected("Message Type ori"::"Inventory.Reservation.AutoReserve", WriteSetTok);
        AssertExpected("Message Type ori"::"Inventory.Item.Create", WriteSetTok);
        AssertExpected("Message Type ori"::"Inventory.ItemCategory.Set", WriteSetTok);
        AssertExpected("Message Type ori"::"Inventory.ItemCharge.Assign", WriteSetTok);
        AssertExpected("Message Type ori"::"Inventory.ItemUnitOfMeasure.Create", WriteSetTok);
        AssertExpected("Message Type ori"::"Inventory.ItemVariant.Create", WriteSetTok);
        AssertExpected("Message Type ori"::"Inventory.NonstockItem.Create", WriteSetTok);
        AssertExpected("Message Type ori"::"Purchase.ReturnOrder.CreateFromPosted", WriteSetTok);
    end;

    local procedure AssertRefusal(MessageType: Enum "Message Type ori"; ExpectedSet: Text; NextStepEn: Text; NextStepIs: Text)
    var
        PreviousLanguage: Integer;
        Response: JsonObject;
        LanguageId: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in Languages() do begin
            GlobalLanguage(LanguageId);
            Response := Execute(MessageType);
            AssertAnswer(Response, LanguageId, ExpectedSet, NextStepEn, NextStepIs);
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertExpected(MessageType: Enum "Message Type ori"; ExpectedSet: Text)
    var
        Response: JsonObject;
    begin
        Response := Execute(MessageType);
        Assert.AreEqual('PermissionDenied', ReadText(Response, 'code'), Format(MessageType));
        Assert.AreEqual(ExpectedSet, ReadText(Response, 'expected'), Format(MessageType));
        Assert.AreNotEqual('', ReadText(Response, 'nextStep'), Format(MessageType));
    end;

    local procedure AssertToolRefusal(BifrostSet: Code[20]; TypeName: Text; Request: JsonObject; ExpectedSet: Text; NextStepEn: Text; NextStepIs: Text)
    var
        ToolServer: Codeunit "MCP Tool Server ori";
        Arguments: JsonObject;
        Response: JsonObject;
        ResultText: Text;
        PreviousLanguage: Integer;
        LanguageId: Integer;
        PreviousDefault: Code[10];
        IsError: Boolean;
    begin
        PreviousLanguage := GlobalLanguage();
        LowerPermissions.SetOutsideO365Scope();
        PreviousDefault := SetDefaultLanguage(LanguageCode(1033));
        Arguments.Add('type', TypeName);
        Arguments.Add('data', Request);
        foreach LanguageId in Languages() do begin
            LowerPermissions.SetOutsideO365Scope();
            // The tool answers in the default language of Bifrost Setup, not in the language of the session.
            SetDefaultLanguage(LanguageCode(LanguageId));
            // The tool runs each message in Codeunit.Run, which needs no open write transaction.
            Commit();
            LowerPermissions.SetExactPermissionSet(BifrostSet);
            LowerPermissions.AddPermissionSet('BIFROST Chat ori');
            GlobalLanguage(LanguageId);
            ToolServer.CallTool('invoke_message_type', Arguments, ResultText, IsError);
            Assert.IsTrue(Response.ReadFrom(ResultText), ResultText);
            AssertAnswer(Response, LanguageId, ExpectedSet, NextStepEn, NextStepIs);
        end;
        LowerPermissions.SetOutsideO365Scope();
        SetDefaultLanguage(PreviousDefault);
        Commit();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure SetDefaultLanguage(NewCode: Code[10]) PreviousCode: Code[10]
    var
        BifrostSetup: Record "Setup ori";
        SetupRef: RecordRef;
    begin
        BifrostSetup.InsertIfNotExists();
        SetupRef.Open(Database::"Setup ori");
        SetupRef.FindFirst();
        // Field 14 is Default Language Code; it is internal in Foundation.
        PreviousCode := CopyStr(Format(SetupRef.Field(14).Value()), 1, MaxStrLen(PreviousCode));
        SetupRef.Field(14).Value(NewCode);
        SetupRef.Modify();
    end;

    local procedure LanguageCode(LanguageId: Integer): Code[10]
    var
        Language: Record Language;
    begin
        Language.SetRange("Windows Language ID", LanguageId);
        if Language.FindFirst() then
            exit(Language.Code);
        Language.Init();
        Language.Code := CopyStr('L' + Format(LanguageId, 0, 9), 1, MaxStrLen(Language.Code));
        Language."Windows Language ID" := LanguageId;
        Language.Insert();
        exit(Language.Code);
    end;

    local procedure AssertAnswer(Response: JsonObject; LanguageId: Integer; ExpectedSet: Text; NextStepEn: Text; NextStepIs: Text)
    var
        AssemblyHeader: Record "Assembly Header";
        Payload: Text;
        ErrorText: Text;
        NextStep: Text;
    begin
        Response.WriteTo(Payload);
        ErrorText := 'Permission denied for this inventory message type.';
        NextStep := NextStepEn;
        if LanguageId = 1039 then begin
            ErrorText := 'Heimild hafnað fyrir þessa birgðaskilaboðategund.';
            NextStep := NextStepIs;
        end;
        Assert.AreEqual('Error', ReadText(Response, 'status'), Payload);
        Assert.AreEqual('PermissionDenied', ReadText(Response, 'code'), Payload);
        Assert.AreEqual(ErrorText, ReadText(Response, 'error'), Payload);
        Assert.AreEqual(ExpectedSet, ReadText(Response, 'expected'), Payload);
        Assert.AreEqual(StrSubstNo(NextStep, AssemblyHeader.TableCaption()), ReadText(Response, 'nextStep'), Payload);
    end;

    local procedure Execute(MessageType: Enum "Message Type ori"): JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Interface "Msg Interface ori";
    begin
        InitArgument(TempArgument);
        Impl := MessageType;
        Impl.ExecuteBifrostTask(TempArgument);
        exit(TempArgument.GetResponseJson());
    end;

    local procedure InitArgument(var TempArgument: Record "Message Argument ori" temporary)
    begin
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
    end;

    local procedure CreateRequest() Request: JsonObject
    begin
        Request.Add('itemNo', 'INV368');
        Request.Add('quantity', 1);
        Request.Add('dueDate', Format(WorkDate(), 0, 9));
    end;

    local procedure PostRequest() Request: JsonObject
    begin
        Request.Add('documentNo', 'INV368');
        Request.Add('expectedCount', 1);
    end;

    local procedure Languages() LanguageIds: List of [Integer]
    begin
        LanguageIds.Add(1033);
        LanguageIds.Add(1039);
    end;

    local procedure ReadText(Response: JsonObject; FieldName: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(FieldName, Token) then
            exit(Token.AsValue().AsText());
    end;
}
