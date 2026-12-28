namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Finance.Dimension;
using Microsoft.Inventory.BOM;
using Microsoft.Inventory.Item;
using Microsoft.Sales.Document;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>
/// Unit tests for Inventory.AssemblyOrder.RefreshLines message type.
/// </summary>
codeunit 96906 "Asm. Order RefreshLines Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        Helper: Codeunit "Assembly Order Test Helper";
        MessageCount: Integer;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure RefreshLines_ExistingOrder_ReturnsSuccess()
    var
        ParentItem, ComponentItem : Record Item;
        AssemblyHeader: Record "Assembly Header";
        RequestJson, ResponseJson : JsonObject;
        StatusToken: JsonToken;
    begin
        // [SCENARIO] Refresh lines for an existing assembly order
        // [GIVEN] An assembly order
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(AssemblyHeader, ParentItem."No.", 3);

        RequestJson.Add('documentNo', AssemblyHeader."No.");

        // [WHEN]
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.RefreshLines", RequestJson, ResponseJson);

        // [THEN]
        Assert.IsTrue(ResponseJson.Get('status', StatusToken), 'status missing');
        Assert.AreEqual('Success', StatusToken.AsValue().AsText(), 'Status should be Success');
    end;

    [Test]
    procedure RefreshLines_MissingIdentifier_ReturnsError()
    var
        RequestJson, ResponseJson : JsonObject;
        StatusToken: JsonToken;
    begin
        // [SCENARIO] Missing identifier returns Error
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.RefreshLines", RequestJson, ResponseJson);
        Assert.IsTrue(ResponseJson.Get('status', StatusToken), 'status missing');
        Assert.AreEqual('Error', StatusToken.AsValue().AsText(), 'Status should be Error');
    end;

    /// <summary>Issue 334: the component lines follow the changed BOM, the header stays, and a repeated call gives the same result.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue334_Refresh_KeepsHeaderAndRebuildsLines()
    var
        ParentItem, ComponentItem, NewComponentItem : Record Item;
        Header: Record "Assembly Header";
        Expected: Text;
        Response: JsonObject;
        Call: Integer;
    begin
        // [GIVEN] An order for 4 with own description, quantity to assemble 1, own dates and own dimension set
        CreateOwnValuesOrder(Header, ParentItem, ComponentItem);
        Expected := HeaderSnapshot(Header);
        // [GIVEN] A changed BOM with the same number of lines
        ReplaceBOMComponent(ParentItem."No.", ComponentItem, NewComponentItem, 2);

        for Call := 1 to 2 do begin
            // [WHEN] The lines are refreshed
            Response := Refresh(Header);

            // [THEN] The header is as before and the lines are exactly those of the BOM
            AssertStatus(Response, 'Success');
            Assert.AreEqual(1, GetInteger(Response, 'linesBefore'), 'linesBefore');
            Assert.AreEqual(1, GetInteger(Response, 'linesAfter'), 'linesAfter');
            Assert.AreEqual(4, GetInteger(Response, 'quantity'), 'quantity is the order quantity');
            Header.Find();
            Assert.AreEqual(Expected, HeaderSnapshot(Header), 'The header values must be kept.');
            AssertOnlyLine(Header, NewComponentItem."No.", 8, 2);
        end;
    end;

    /// <summary>Issue 334: an own unit of measure on the order is kept and the line quantity follows it.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue334_Refresh_KeepsUnitOfMeasure()
    var
        ParentItem, ComponentItem : Record Item;
        ItemUnitOfMeasure: Record "Item Unit of Measure";
        Header: Record "Assembly Header";
        LibraryInventory: Codeunit "Library - Inventory";
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        LibraryInventory.CreateItemUnitOfMeasureCode(ItemUnitOfMeasure, ParentItem."No.", 6);
        Helper.CreateAssemblyOrder(Header, ParentItem."No.", 4);
        Header.Validate("Unit of Measure Code", ItemUnitOfMeasure.Code);
        Header.Modify(true);

        AssertStatus(Refresh(Header), 'Success');

        Header.Find();
        Assert.AreEqual(ItemUnitOfMeasure.Code, Header."Unit of Measure Code", 'Unit of measure');
        AssertOnlyLine(Header, ComponentItem."No.", 24, 24);
    end;

    /// <summary>Issue 334: a Released order is refused in both languages and nothing changes.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue334_ReleasedOrder_IsRefused()
    var
        ParentItem, ComponentItem, NewComponentItem : Record Item;
        Header: Record "Assembly Header";
        ErrorText: Text;
        PreviousLanguage: Integer;
        Language: Integer;
    begin
        CreateOwnValuesOrder(Header, ParentItem, ComponentItem);
        Header.Status := Header.Status::Released;
        Header.Modify();
        ReplaceBOMComponent(ParentItem."No.", ComponentItem, NewComponentItem, 2);
        Commit(); // Keep the fixture across the rollback of the refused call.
        PreviousLanguage := GlobalLanguage();
        foreach Language in LanguageList() do begin
            GlobalLanguage(Language);
            asserterror Refresh(Header);
            ErrorText := GetLastErrorText();
            GlobalLanguage(PreviousLanguage);
            Assert.IsTrue(ErrorText.Contains(Header."No."), ErrorText);
            AssertOnlyLine(Header, ComponentItem."No.", 4, 1);
        end;
    end;

    /// <summary>Issue 334: a blocked parent item is refused and the lines stay.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue334_BlockedParentItem_IsRefused()
    var
        ParentItem, ComponentItem, NewComponentItem : Record Item;
        Header: Record "Assembly Header";
    begin
        CreateOwnValuesOrder(Header, ParentItem, ComponentItem);
        ReplaceBOMComponent(ParentItem."No.", ComponentItem, NewComponentItem, 2);
        ParentItem.Find();
        ParentItem.Validate(Blocked, true);
        ParentItem.Modify(true);
        Commit(); // Keep the fixture across the rollback of the refused call.

        asserterror Refresh(Header);

        Assert.IsTrue(GetLastErrorText().Contains(ParentItem."No."), GetLastErrorText());

        AssertOnlyLine(Header, ComponentItem."No.", 4, 1);
    end;

    /// <summary>Issue 334: an assemble-to-order order stays under the control of its sales line.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue334_AssembleToOrder_IsRefused()
    var
        ParentItem, ComponentItem, NewComponentItem : Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        Header: Record "Assembly Header";
        LibrarySales: Codeunit "Library - Sales";
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        ParentItem.Find();
        ParentItem.Validate("Assembly Policy", ParentItem."Assembly Policy"::"Assemble-to-Order");
        ParentItem.Modify(true);
        LibrarySales.CreateSalesDocumentWithItem(
            SalesHeader, SalesLine, SalesHeader."Document Type"::Order, '', ParentItem."No.", 4, '', WorkDate());
        Assert.IsTrue(SalesLine.AsmToOrderExists(Header), 'The fixture needs an assemble-to-order order.');
        ReplaceBOMComponent(ParentItem."No.", ComponentItem, NewComponentItem, 2);
        Commit(); // Keep the fixture across the rollback of the refused call.

        asserterror Refresh(Header);

        Assert.IsTrue(GetLastErrorText().Contains(Header."No."), GetLastErrorText());
        AssertOnlyLine(Header, ComponentItem."No.", 4, 4);
    end;

    /// <summary>Issue 334: a caller with Bifrost Full Access and the native business user permissions, not SUPER, can refresh.</summary>
    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Issue334_RestrictedCaller_RefreshesLines()
    var
        ParentItem, ComponentItem, NewComponentItem : Record Item;
        Header: Record "Assembly Header";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Response: JsonObject;
        Expected: Text;
    begin
        CreateOwnValuesOrder(Header, ParentItem, ComponentItem);
        Expected := HeaderSnapshot(Header);
        ReplaceBOMComponent(ParentItem."No.", ComponentItem, NewComponentItem, 2);

        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
        Response := Refresh(Header);
        LowerPermissions.SetOutsideO365Scope();

        AssertStatus(Response, 'Success');
        AssertNoWarnings(Response);
        Header.Find();
        Assert.AreEqual(Expected, HeaderSnapshot(Header), 'The header values must be kept.');
        AssertOnlyLine(Header, NewComponentItem."No.", 8, 2);
    end;

    /// <summary>Issue 369: components due before the work date give one warning and no message box, in both languages.</summary>
    [Test]
    procedure Issue369_EarlyDueDate_GivesOneWarning()
    var
        Header: Record "Assembly Header";
        Language: Integer;
    begin
        // Without a message handler the test fails when Business Central opens the message box.
        CreateIssue369Order(Header, WorkDate() - 1);
        foreach Language in LanguageList() do
            AssertOneWarning(RefreshIssue369Order(Header, Language), WorkDate() - 1, Language);
    end;

    /// <summary>Issue 369: components due on or after the work date give an empty warnings field.</summary>
    [Test]
    procedure Issue369_LaterDueDate_GivesNoWarning()
    var
        Header: Record "Assembly Header";
        Language: Integer;
    begin
        foreach Language in LanguageList() do begin
            CreateIssue369Order(Header, WorkDate());
            AssertNoWarnings(RefreshIssue369Order(Header, Language));
            CreateIssue369Order(Header, WorkDate() + 20);
            AssertNoWarnings(RefreshIssue369Order(Header, Language));
        end;
    end;

    /// <summary>Issue 369: after the call Business Central shows its own message box again for work outside the message type.</summary>
    [Test]
    [HandlerFunctions('CountMessageHandler')]
    procedure Issue369_MessageBoxStaysOutsideTheCall()
    var
        Header: Record "Assembly Header";
        AssemblyLineManagement: Codeunit "Assembly Line Management";
    begin
        CreateIssue369Order(Header, WorkDate() - 1);
        MessageCount := 0;
        AssertOneWarning(RefreshIssue369Order(Header, 1033), WorkDate() - 1, 1033);
        Assert.AreEqual(0, MessageCount, 'No message box during the call.');

        Header.Find();
        AssemblyLineManagement.UpdateAssemblyLines(Header, Header, Header.FieldNo("Item No."), true, 0, Header.FieldNo("Item No."));

        Assert.AreEqual(1, MessageCount, 'The native message box is back after the call.');
    end;

    /// <summary>Issue 369: an error while the lines are built does not leave the message box switched off for later work in the session.</summary>
    [Test]
    [HandlerFunctions('CountMessageHandler')]
    procedure Issue369_MessageBoxIsBackAfterAnError()
    var
        ComponentItem: Record Item;
        FailingHeader, Header : Record "Assembly Header";
        FailingLine: Record "Assembly Line";
        AssemblyLineManagement: Codeunit "Assembly Line Management";
    begin
        CreateIssue369Order(Header, WorkDate() - 1);
        CreateIssue369Order(FailingHeader, WorkDate() - 1);
        // The check of the parent item passes. The blocked component is refused while Business Central builds the lines.
        FailingLine.SetRange("Document Type", FailingHeader."Document Type");
        FailingLine.SetRange("Document No.", FailingHeader."No.");
        FailingLine.FindLast();
        ComponentItem.Get(FailingLine."No.");
        ComponentItem.Validate(Blocked, true);
        ComponentItem.Modify(true);
        Commit(); // Keep the fixture across the rollback of the refused call.
        MessageCount := 0;

        asserterror Refresh(FailingHeader);
        Assert.IsTrue(GetLastErrorText().Contains(ComponentItem."No."), GetLastErrorText());
        Assert.AreEqual(0, MessageCount, 'No message box during the call.');

        AssemblyLineManagement.UpdateAssemblyLines(Header, Header, Header.FieldNo("Item No."), true, 0, Header.FieldNo("Item No."));

        Assert.AreEqual(1, MessageCount, 'The native message box is back after the error.');
    end;

    /// <summary>Issue 369: the help lists the field warnings, in English for both languages.</summary>
    [Test]
    procedure Issue369_Help_ListsWarnings()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        FieldToken, Token : JsonToken;
        Language, PreviousLanguage, Found : Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        foreach Language in LanguageList() do begin
            Clear(Contract);
            GlobalLanguage(Language);
            Assert.IsTrue(ContractMgt.GetContract("Message Type ori"::"Inventory.AssemblyOrder.RefreshLines", Contract), 'The type has a help contract.');
            GlobalLanguage(PreviousLanguage);
            Found := 0;
            Contract.SelectToken('response.fields', Token);
            foreach FieldToken in Token.AsArray() do begin
                FieldToken.AsObject().Get('name', Token);
                if Token.AsValue().AsText() = 'warnings' then begin
                    Found += 1;
                    FieldToken.AsObject().Get('type', Token);
                    Assert.AreEqual('array', Token.AsValue().AsText(), 'Type of warnings.');
                    FieldToken.AsObject().Get('description', Token);
                    Assert.IsTrue(Token.AsValue().AsText().Contains('due before the work date'), Token.AsValue().AsText());
                end;
            end;
            Assert.AreEqual(1, Found, 'The help lists warnings once.');
        end;
    end;

    local procedure CreateIssue369Order(var Header: Record "Assembly Header"; StartingDate: Date)
    var
        ParentItem, ComponentItem, SecondComponentItem : Record Item;
        BOMComponent: Record "BOM Component";
        LibraryAssembly: Codeunit "Library - Assembly";
        LibraryInventory: Codeunit "Library - Inventory";
        ActualWorkDate: Date;
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        LibraryInventory.CreateItem(SecondComponentItem);
        LibraryAssembly.CreateAssemblyListComponent(
            BOMComponent.Type::Item, SecondComponentItem."No.", ParentItem."No.", '', BOMComponent."Resource Usage Type", 1, true);
        // Time: the order is entered on an earlier work date, so the fixture itself shows no message box.
        ActualWorkDate := WorkDate();
        WorkDate(ActualWorkDate - 60);
        Clear(Header);
        LibraryAssembly.CreateAssemblyHeader(Header, ActualWorkDate, ParentItem."No.", '', 4, '');
        WorkDate(ActualWorkDate);
        Header."Due Date" := StartingDate + 1;
        Header."Ending Date" := StartingDate;
        Header."Starting Date" := StartingDate;
        Header.Modify(true);
    end;

    local procedure RefreshIssue369Order(Header: Record "Assembly Header"; Language: Integer) Response: JsonObject
    var
        Line: Record "Assembly Line";
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(Language);
        Response := Refresh(Header);
        GlobalLanguage(PreviousLanguage);
        AssertStatus(Response, 'Success');
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        Line.SetRange("Due Date", Header."Starting Date");
        Assert.AreEqual(2, Line.Count(), 'Both components are due on the starting date.');
    end;

    local procedure AssertNoWarnings(Response: JsonObject)
    begin
        Assert.AreEqual(0, GetWarnings(Response).Count(), 'warnings must be empty.');
    end;

    local procedure AssertOneWarning(Response: JsonObject; DueDate: Date; Language: Integer)
    var
        Token: JsonToken;
        Expected: Text;
        EnglishTok: Label 'The due date %1 is before the work date %2 on one or more component lines.', Locked = true;
        IcelandicTok: Label 'Eindaginn %1 er á undan vinnudagsetningunni %2 í einni eða fleiri íhlutalínum.', Locked = true;
    begin
        Assert.AreEqual(1, GetWarnings(Response).Count(), 'Exactly one warning.');
        GetWarnings(Response).Get(0, Token);
        if Language = 1039 then
            Expected := StrSubstNo(IcelandicTok, Format(DueDate, 0, 9), Format(WorkDate(), 0, 9))
        else
            Expected := StrSubstNo(EnglishTok, Format(DueDate, 0, 9), Format(WorkDate(), 0, 9));
        Assert.AreEqual(Expected, Token.AsValue().AsText(), 'Warning text.');
    end;

    local procedure GetWarnings(Response: JsonObject): JsonArray
    var
        Token: JsonToken;
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.IsTrue(Response.Get('warnings', Token), ResponseText);
        exit(Token.AsArray());
    end;

    local procedure CreateOwnValuesOrder(var Header: Record "Assembly Header"; var ParentItem: Record Item; var ComponentItem: Record Item)
    var
        DimensionValue: Record "Dimension Value";
        LibraryDimension: Codeunit "Library - Dimension";
    begin
        Helper.CreateAssemblyItemWithBOM(ParentItem, ComponentItem);
        Helper.CreateAssemblyOrder(Header, ParentItem."No.", 4);
        Header."Due Date" := WorkDate() + 20;
        Header."Ending Date" := WorkDate() + 15;
        Header."Starting Date" := WorkDate() + 10;
        Header."Posting Date" := WorkDate() + 2;
        Header.Validate("Quantity to Assemble", 1);
        Header.Validate(Description, 'Own description 334');
        LibraryDimension.GetGlobalDimCodeValue(1, DimensionValue);
        Header."Shortcut Dimension 1 Code" := DimensionValue.Code;
        Header."Dimension Set ID" := LibraryDimension.CreateDimSet(0, DimensionValue."Dimension Code", DimensionValue.Code);
        Header.Modify(true);
    end;

    local procedure HeaderSnapshot(Header: Record "Assembly Header"): Text
    var
        SnapshotTok: Label '%1|%2|%3|%4|%5|%6|%7|%8|%9', Locked = true;
    begin
        exit(
            StrSubstNo(SnapshotTok, Header.Description, Header.Quantity, Header."Quantity to Assemble", Header."Variant Code",
                Header."Unit of Measure Code", Header."Location Code", Header."Bin Code", Header."Posting Date", Header."Starting Date") +
            StrSubstNo(SnapshotTok, Header."Ending Date", Header."Due Date", Header."Dimension Set ID",
                Header."Shortcut Dimension 1 Code", Header."Shortcut Dimension 2 Code", Header.Status, '', '', ''));
    end;

    local procedure ReplaceBOMComponent(ParentItemNo: Code[20]; OldComponentItem: Record Item; var NewComponentItem: Record Item; QuantityPer: Decimal)
    var
        BOMComponent: Record "BOM Component";
        LibraryInventory: Codeunit "Library - Inventory";
        LibraryAssembly: Codeunit "Library - Assembly";
    begin
        BOMComponent.SetRange("Parent Item No.", ParentItemNo);
        BOMComponent.SetRange("No.", OldComponentItem."No.");
        BOMComponent.FindFirst();
        BOMComponent.Delete(true);
        LibraryInventory.CreateItem(NewComponentItem);
        LibraryAssembly.CreateAssemblyListComponent(
            BOMComponent.Type::Item, NewComponentItem."No.", ParentItemNo, '', BOMComponent."Resource Usage Type", QuantityPer, true);
    end;

    local procedure Refresh(Header: Record "Assembly Header") Response: JsonObject
    var
        Request: JsonObject;
    begin
        Request.Add('documentNo', Header."No.");
        Helper.ProcessMessage("Message Type ori"::"Inventory.AssemblyOrder.RefreshLines", Request, Response);
    end;

    local procedure AssertOnlyLine(Header: Record "Assembly Header"; ItemNo: Code[20]; Quantity: Decimal; QuantityToConsume: Decimal)
    var
        Line: Record "Assembly Line";
    begin
        Line.SetRange("Document Type", Header."Document Type");
        Line.SetRange("Document No.", Header."No.");
        Assert.AreEqual(1, Line.Count(), 'Number of component lines');
        Line.FindFirst();
        Assert.AreEqual(ItemNo, Line."No.", 'Component item');
        Assert.AreEqual(Quantity, Line.Quantity, 'Component quantity');
        Assert.AreEqual(QuantityToConsume, Line."Quantity to Consume", 'Quantity to consume');
    end;

    local procedure AssertStatus(Response: JsonObject; Expected: Text)
    var
        Token: JsonToken;
        ResponseText: Text;
    begin
        Response.WriteTo(ResponseText);
        Assert.IsTrue(Response.Get('status', Token), ResponseText);
        Assert.AreEqual(Expected, Token.AsValue().AsText(), ResponseText);
    end;

    local procedure GetInteger(Response: JsonObject; KeyName: Text): Integer
    var
        Token: JsonToken;
    begin
        Response.Get(KeyName, Token);
        exit(Token.AsValue().AsInteger());
    end;

    local procedure LanguageList() Languages: List of [Integer]
    begin
        Languages.Add(1033);
        Languages.Add(1039);
    end;

    [MessageHandler]
    procedure MessageHandler(Message: Text[1024])
    begin
        // Swallow BC base-app informational messages (e.g. due-date warning on assembly lines).
    end;

    [MessageHandler]
    procedure CountMessageHandler(Message: Text[1024])
    begin
        MessageCount += 1;
    end;
}
