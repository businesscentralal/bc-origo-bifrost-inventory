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
        Header.Find();
        Assert.AreEqual(Expected, HeaderSnapshot(Header), 'The header values must be kept.');
        AssertOnlyLine(Header, NewComponentItem."No.", 8, 2);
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
}
