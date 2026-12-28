namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Inventory.Item.Catalog;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Tracking;
using Microsoft.Sales.Document;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>
/// Inventory.Reservation.AutoReserve: happy path, edge cases, refusals and help.
/// </summary>
codeunit 96958 "Reserv. AutoReserve Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibrarySales: Codeunit "Library - Sales";

    [Test]
    procedure AutoReserve_SalesLineWithStock_ReservesFully()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ResponseJson: JsonObject;
        Entries: JsonArray;
        EntryToken: JsonToken;
    begin
        // [GIVEN] An item with 5 in stock and a sales order line for 2.
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 5);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 2);
        // [WHEN] The line is auto-reserved.
        ResponseJson := CallAuto(LineRequest(SalesLine));
        // [THEN] All 2 are reserved from the item ledger entry, and the entry made is listed.
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual(2, ReadDecimal(ResponseJson, 'reserved'), 'reserved');
        Assert.AreEqual(2, ReadDecimal(ResponseJson, 'reservedQuantity'), 'reservedQuantity');
        Assert.IsTrue(ReadBoolean(ResponseJson, 'fullyReserved'), 'fullyReserved');
        Assert.AreEqual(Format(SalesLine.SystemId, 0, 4), ReadText(ResponseJson, 'systemId'), 'systemId');
        Entries := ReadArray(ResponseJson, 'entries');
        Assert.AreEqual(1, Entries.Count(), 'entries made');
        Entries.Get(0, EntryToken);
        Assert.AreEqual(Database::"Item Ledger Entry", ReadDecimal(EntryToken.AsObject(), 'supplyType'), 'supply is inventory');
        Assert.AreEqual(Item."No.", ReadText(EntryToken.AsObject(), 'itemNo'), 'itemNo');
        SalesLine.Find();
        SalesLine.CalcFields("Reserved Quantity");
        Assert.AreEqual(2, SalesLine."Reserved Quantity", 'line reserved quantity');
        Cleanup(SalesHeader, Item."No.");
    end;

    [Test]
    procedure AutoReserve_BySystemIdWithQuantity_ReservesPart()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        // [GIVEN] An item with 5 in stock and a sales order line for 3.
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 5);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 3);
        // [WHEN] Only 1 is requested, by SystemId.
        RequestJson.Add('systemId', Format(SalesLine.SystemId, 0, 4));
        RequestJson.Add('quantity', 1);
        ResponseJson := CallAuto(RequestJson);
        // [THEN] 1 is reserved and the line is not fully reserved.
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual(1, ReadDecimal(ResponseJson, 'reserved'), 'reserved');
        Assert.IsFalse(ReadBoolean(ResponseJson, 'fullyReserved'), 'fullyReserved');
        Cleanup(SalesHeader, Item."No.");
    end;

    [Test]
    procedure AutoReserve_AlreadyFullyReserved_ReturnsZero()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ResponseJson: JsonObject;
    begin
        // [GIVEN] A sales order line that is already fully reserved.
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 5);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 2);
        ResponseJson := CallAuto(LineRequest(SalesLine));
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), ReadText(ResponseJson, 'error'));
        // [WHEN] It is auto-reserved again.
        ResponseJson := CallAuto(LineRequest(SalesLine));
        // [THEN] Success with reserved 0, fullyReserved true and no new entries.
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual(0, ReadDecimal(ResponseJson, 'reserved'), 'reserved');
        Assert.IsTrue(ReadBoolean(ResponseJson, 'fullyReserved'), 'fullyReserved');
        Assert.AreEqual(0, ReadArray(ResponseJson, 'entries').Count(), 'no new entries');
        Cleanup(SalesHeader, Item."No.");
    end;

    [Test]
    procedure AutoReserve_ReserveNever_ReturnsPreconditionFailed()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ResponseJson: JsonObject;
    begin
        // [GIVEN] An item with Reserve = Never.
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Never, 5);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 1);
        // [WHEN] Its sales line is auto-reserved.
        ResponseJson := CallAuto(LineRequest(SalesLine));
        // [THEN] PreconditionFailed with the nextStep, and nothing is written.
        Assert.AreEqual('PreconditionFailed', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('Change the item''s Reserve setting or reserve manually.', ReadText(ResponseJson, 'nextStep'), 'nextStep');
        Assert.AreEqual(0, CountReservations(Item."No."), 'nothing written');
        Cleanup(SalesHeader, Item."No.");
    end;

    [Test]
    procedure AutoReserve_SalesQuoteLine_ReturnsPreconditionFailed()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        // [GIVEN] A sales quote line, identified by SystemId.
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 5);
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Quote, '');
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, Item."No.", 1);
        RequestJson.Add('systemId', Format(SalesLine.SystemId, 0, 4));
        // [WHEN] It is auto-reserved.
        ResponseJson := CallAuto(RequestJson);
        // [THEN] PreconditionFailed: only sales order lines are reserved. Nothing is written.
        Assert.AreEqual('PreconditionFailed', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual(0, CountReservations(Item."No."), 'nothing written');
        Cleanup(SalesHeader, Item."No.");
    end;

    [Test]
    procedure AutoReserve_PartialSupply_ReturnsLinesSkippedAndRollsBack()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ResponseJson: JsonObject;
    begin
        // [GIVEN] 1 in stock and a sales order line for 5.
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 1);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 5);
        // [WHEN] The line is auto-reserved.
        ResponseJson := CallAuto(LineRequest(SalesLine));
        // [THEN] LinesSkipped with the nextStep, and the partial reservation of 1 is rolled back.
        Assert.AreEqual('LinesSkipped', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('Read Inventory.Reservation.Get for what was reserved.', ReadText(ResponseJson, 'nextStep'), 'nextStep');
        Assert.AreEqual(0, CountReservations(Item."No."), 'partial reservation was rolled back');
        Cleanup(SalesHeader, Item."No.");
    end;

    [Test]
    procedure AutoReserve_MissingLine_ReturnsRecordNotFound()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        RequestJson.Add('documentType', 'Order');
        RequestJson.Add('documentNo', 'MISSING112');
        RequestJson.Add('lineNo', 10000);
        ResponseJson := CallAuto(RequestJson);
        Assert.AreEqual('RecordNotFound', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('Check the document and line no.', ReadText(ResponseJson, 'nextStep'), 'nextStep');
    end;

    [Test]
    procedure AutoReserve_UnknownSystemId_ReturnsRecordNotFound()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        RequestJson.Add('systemId', Format(CreateGuid(), 0, 4));
        ResponseJson := CallAuto(RequestJson);
        Assert.AreEqual('RecordNotFound', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('systemId', ReadText(ResponseJson, 'parameter'), 'parameter');
    end;

    [Test]
    procedure AutoReserve_UnknownKey_ReturnsUnknownParameter()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        RequestJson.Add('documentType', 'Order');
        RequestJson.Add('documentNo', 'MISSING112');
        RequestJson.Add('lineNo', 10000);
        RequestJson.Add('extra', 'no');
        ResponseJson := CallAuto(RequestJson);
        Assert.AreEqual('UnknownParameter', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreNotEqual('', ReadText(ResponseJson, 'nextStep'), 'nextStep');
    end;

    [Test]
    procedure AutoReserve_MissingKeys_ReturnsMissingParameter()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        ResponseJson := CallAuto(RequestJson);
        Assert.AreEqual('MissingParameter', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('Send documentType, documentNo and lineNo, or systemId.', ReadText(ResponseJson, 'nextStep'), 'nextStep');
    end;

    [Test]
    procedure AutoReserve_MissingLineNo_ReturnsMissingParameter()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        RequestJson.Add('documentType', 'Order');
        RequestJson.Add('documentNo', 'MISSING112');
        ResponseJson := CallAuto(RequestJson);
        Assert.AreEqual('MissingParameter', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('lineNo', ReadText(ResponseJson, 'parameter'), 'parameter');
    end;

    [Test]
    procedure AutoReserve_BadLineNo_ReturnsInvalidParameterFormat()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        RequestJson.Add('documentType', 'Order');
        RequestJson.Add('documentNo', 'MISSING112');
        RequestJson.Add('lineNo', 'nope');
        ResponseJson := CallAuto(RequestJson);
        Assert.AreEqual('InvalidParameterFormat', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('Send lineNo as an integer.', ReadText(ResponseJson, 'nextStep'), 'nextStep');
    end;

    [Test]
    procedure AutoReserve_ZeroQuantity_ReturnsInvalidParameter()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        RequestJson.Add('documentType', 'Order');
        RequestJson.Add('documentNo', 'MISSING112');
        RequestJson.Add('lineNo', 10000);
        RequestJson.Add('quantity', 0);
        ResponseJson := CallAuto(RequestJson);
        Assert.AreEqual('InvalidParameter', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('quantity', ReadText(ResponseJson, 'parameter'), 'parameter');
    end;

    [Test]
    procedure AutoReserve_QuoteDocumentType_ReturnsInvalidParameter()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        RequestJson.Add('documentType', 'Quote');
        RequestJson.Add('documentNo', 'MISSING112');
        RequestJson.Add('lineNo', 10000);
        ResponseJson := CallAuto(RequestJson);
        Assert.AreEqual('InvalidParameter', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('documentType', ReadText(ResponseJson, 'parameter'), 'parameter');
    end;

    [Test]
    procedure AutoReserve_SystemIdAndDocument_ReturnsConflictingIdentifiers()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        RequestJson.Add('systemId', '00000000-0000-0000-0000-000000000001');
        RequestJson.Add('documentNo', 'MISSING112');
        ResponseJson := CallAuto(RequestJson);
        Assert.AreEqual('ConflictingIdentifiers', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('Send systemId or the document keys, not both.', ReadText(ResponseJson, 'nextStep'), 'nextStep');
    end;

    [Test]
    procedure AutoReserve_Help_CoversRefusalsInBothLanguages()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        AutoImpl: Codeunit "Reserv. AutoReserve Impl ori";
        Contract: JsonObject;
        ContractText: Text;
        EnglishNotes: Text;
        IcelandicNotes: Text;
        PreviousLanguage: Integer;
    begin
        // [WHEN] The help contract is read.
        Assert.IsTrue(ContractMgt.GetContract("Message Type ori"::"Inventory.Reservation.AutoReserve", Contract), 'contract');
        Contract.WriteTo(ContractText);
        // [THEN] Every refusal code and the parameters are documented, and no AL object is named.
        Assert.IsTrue(ContractText.Contains('PreconditionFailed'), 'PreconditionFailed');
        Assert.IsTrue(ContractText.Contains('LinesSkipped'), 'LinesSkipped');
        Assert.IsTrue(ContractText.Contains('RecordNotFound'), 'RecordNotFound');
        Assert.IsTrue(ContractText.Contains('ConflictingIdentifiers'), 'ConflictingIdentifiers');
        Assert.IsTrue(ContractText.Contains('PermissionDenied'), 'PermissionDenied');
        Assert.IsTrue(ContractText.Contains('Read Inventory.Reservation.Get for what was reserved.'), 'LinesSkipped nextStep');
        Assert.IsTrue(Contract.Contains('examples'), 'examples');
        Assert.IsFalse(ContractText.Contains('Reservation Management'), 'no codeunit names');
        Assert.IsFalse(ContractText.Replace('"permissionSet":"BIFROST Full ori"', '').Replace('"permissionSet":"BIFROST Read ori"', '').Contains(' ori"'), 'no object names outside the structured effect.permissionSet field');
        // [THEN] The notes follow the language of the call.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        Assert.IsTrue(AutoImpl.GetNotes(EnglishNotes), 'English notes');
        GlobalLanguage(1039);
        Assert.IsTrue(AutoImpl.GetNotes(IcelandicNotes), 'Icelandic notes');
        GlobalLanguage(PreviousLanguage);
        Assert.AreNotEqual(EnglishNotes, IcelandicNotes, 'notes follow LCID 1039');
    end;

    /// <summary>Issue 383: a fully shipped line asks for a line with an outstanding quantity.</summary>
    [Test]
    procedure Issue383_ShippedLine_AsksForOutstandingQuantity()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        // [GIVEN] A sales order line that is fully shipped and not invoiced.
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 5);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 2);
        LibrarySales.PostSalesDocument(SalesHeader, true, false);
        SalesLine.Find();
        Assert.AreEqual(0, SalesLine."Outstanding Quantity", 'The line is closed.');
        // [WHEN] [THEN] The refusal names the outstanding quantity in expected and nextStep.
        VerifyIssue383Refusal(SalesLine, 1033, 'lineNo', 'The line has no outstanding quantity.', 'a sales order line with an outstanding quantity', 'Choose a sales order line with an outstanding quantity.');
        VerifyIssue383Refusal(SalesLine, 1039, 'lineNo', 'Línan hefur ekkert útistandandi magn.', 'sölupöntunarlína sem hefur útistandandi magn', 'Veldu sölupöntunarlínu sem hefur útistandandi magn.');
    end;

    /// <summary>Issue 383: a sales quote line asks for a line on a sales order.</summary>
    [Test]
    procedure Issue383_QuoteLine_AsksForSalesOrder()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 5);
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Quote, '');
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, Item."No.", 1);
        VerifyIssue383Refusal(SalesLine, 1033, 'documentType', 'Only sales order lines can be auto-reserved.', 'Order', 'Choose a line on a sales order.');
        VerifyIssue383Refusal(SalesLine, 1039, 'documentType', 'Aðeins er hægt að taka sölupöntunarlínur sjálfvirkt frá.', 'Order', 'Veldu línu á sölupöntun.');
        Cleanup(SalesHeader, Item."No.");
    end;

    /// <summary>Issue 383: a comment line asks for an item line.</summary>
    [Test]
    procedure Issue383_CommentLine_AsksForItemLine()
    var
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        EnableReservations();
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Order, '');
        LibrarySales.CreateSalesLineSimple(SalesLine, SalesHeader);
        SalesLine.Validate(Type, SalesLine.Type::" ");
        SalesLine.Validate(Description, 'Comment');
        SalesLine.Modify(true);
        VerifyIssue383Refusal(SalesLine, 1033, 'lineNo', 'The line is not an item line.', ReservableEnglish(), 'Choose an item line.');
        VerifyIssue383Refusal(SalesLine, 1039, 'lineNo', 'Línan er ekki vörulína.', ReservableIcelandic(), 'Veldu vörulínu.');
        Cleanup(SalesHeader, '');
    end;

    /// <summary>Issue 383: a service item asks for an inventory item, although Business Central set Reserve to Never on it.</summary>
    [Test]
    procedure Issue383_ServiceItem_AsksForInventoryItem()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        EnableReservations();
        LibraryInventory.CreateServiceTypeItem(Item);
        Item.Validate(Type, Item.Type::Service);
        Item.Modify(true);
        Assert.AreEqual(Item.Reserve::Never, Item.Reserve, 'Business Central sets Never on a service item.');
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 1);
        VerifyIssue383Refusal(SalesLine, 1033, 'lineNo', 'Item ' + Item."No." + ' is not an inventory item.', ReservableEnglish(), 'Choose a line with an inventory item.');
        VerifyIssue383Refusal(SalesLine, 1039, 'lineNo', 'Vara ' + Item."No." + ' er ekki birgðavara.', ReservableIcelandic(), 'Veldu línu með birgðavöru.');
        Cleanup(SalesHeader, Item."No.");
    end;

    /// <summary>Issue 383: a line whose item no longer exists asks for an inventory item.</summary>
    [Test]
    procedure Issue383_MissingItem_AsksForInventoryItem()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        EnableReservations();
        LibraryInventory.CreateItem(Item);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 1);
        SalesLine."No." := 'MISSING383';
        SalesLine.Modify(false);
        VerifyIssue383Refusal(SalesLine, 1033, 'lineNo', 'Item MISSING383 is not an inventory item.', ReservableEnglish(), 'Choose a line with an inventory item.');
        VerifyIssue383Refusal(SalesLine, 1039, 'lineNo', 'Vara MISSING383 er ekki birgðavara.', ReservableIcelandic(), 'Veldu línu með birgðavöru.');
        SalesLine."No." := Item."No.";
        SalesLine.Modify(false);
        Cleanup(SalesHeader, Item."No.");
    end;

    /// <summary>Issue 383: a drop shipment line asks for another line, although Business Central set Reserve to Never on it.</summary>
    [Test]
    procedure Issue383_DropShipment_AsksForOtherLine()
    begin
        VerifyIssue383Purchasing(true);
    end;

    /// <summary>Issue 383: a special order line asks for another line, although Business Central set Reserve to Never on it.</summary>
    [Test]
    procedure Issue383_SpecialOrder_AsksForOtherLine()
    begin
        VerifyIssue383Purchasing(false);
    end;

    /// <summary>Issue 383: a line without a shipment date asks for the date.</summary>
    [Test]
    procedure Issue383_NoShipmentDate_AsksForDate()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 5);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 1);
        SalesLine."Shipment Date" := 0D;
        SalesLine.Modify(false);
        VerifyIssue383Refusal(SalesLine, 1033, 'lineNo', 'The line has no shipment date.', ReservableEnglish(), 'Enter a shipment date on the line, then try again.');
        VerifyIssue383Refusal(SalesLine, 1039, 'lineNo', 'Línan hefur engan afhendingardag.', ReservableIcelandic(), 'Skráðu afhendingardag á línuna og reyndu aftur.');
        // [WHEN] The next step is followed. [THEN] The line is reserved.
        SalesLine.Validate("Shipment Date", WorkDate());
        SalesLine.Modify(true);
        ResponseJson := CallAuto(LineRequest(SalesLine));
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), ReadText(ResponseJson, 'error'));
        Cleanup(SalesHeader, Item."No.");
    end;

    /// <summary>Issue 383: Reserve set to Never, on the item or only on the line, keeps its next step.</summary>
    [Test]
    procedure Issue383_ReserveNever_KeepsNextStep()
    begin
        VerifyIssue383Never(true);
        VerifyIssue383Never(false);
    end;

    /// <summary>Issue 383: a caller with Bifrost Full Access and the native business user permissions, not SUPER, gets the same next step.</summary>
    [Test]
    procedure Issue383_RestrictedCaller_GetsTheNextStep()
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        ResponseJson: JsonObject;
    begin
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 5);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 2);
        LibrarySales.PostSalesDocument(SalesHeader, true, false);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('D365 BUS FULL ACCESS');
        CallIssue383(SalesLine, 1033, ResponseJson);
        LowerPermissions.SetOutsideO365Scope();
        Assert.AreEqual('PreconditionFailed', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual('Choose a sales order line with an outstanding quantity.', ReadText(ResponseJson, 'nextStep'), 'nextStep');
    end;

    /// <summary>Issue 383: the help lists each PreconditionFailed cause with its own fix, in English for both languages.</summary>
    [Test]
    procedure Issue383_Help_ListsFixPerCause()
    var
        AutoImpl: Codeunit "Reserv. AutoReserve Impl ori";
        Errors: JsonArray;
        ErrorsText: Text;
        LanguageId: Integer;
        PreviousLanguage: Integer;
        Languages: List of [Integer];
    begin
        Languages.Add(1033);
        Languages.Add(1039);
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in Languages do begin
            Clear(Errors);
            GlobalLanguage(LanguageId);
            AutoImpl.GetErrors(Errors);
            GlobalLanguage(PreviousLanguage);
            Errors.WriteTo(ErrorsText);
            Assert.IsTrue(ErrorsText.Contains('Change the item''s Reserve setting or reserve manually.'), 'Reserve Never');
            Assert.IsTrue(ErrorsText.Contains('Choose an item line on a sales order that has an inventory item and is not a drop shipment or special order.'), 'wrong kind of line');
            Assert.IsTrue(ErrorsText.Contains('Enter a shipment date on the line, then try again.'), 'shipment date');
            Assert.IsTrue(ErrorsText.Contains('Choose a sales order line with an outstanding quantity.'), 'outstanding quantity');
        end;
    end;

    [Test]
    procedure ReservationEntry_RemainsWriteRestricted()
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        Assert.IsTrue(TempArgument.IsTableWriteRestrictedForDataRecords(Database::"Reservation Entry", false), 'Reservation Entry stays behind the reservation write guard');
    end;

    local procedure VerifyIssue383Purchasing(DropShipment: Boolean)
    var
        Item: Record Item;
        Purchasing: Record Purchasing;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        LibraryPurchase: Codeunit "Library - Purchase";
    begin
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 5);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 1);
        LibraryPurchase.CreatePurchasingCode(Purchasing);
        Purchasing.Validate("Drop Shipment", DropShipment);
        Purchasing.Validate("Special Order", not DropShipment);
        Purchasing.Modify(true);
        SalesLine.Validate("Purchasing Code", Purchasing.Code);
        SalesLine.Modify(true);
        Assert.AreEqual(SalesLine.Reserve::Never, SalesLine.Reserve, 'Business Central sets Never on the line.');
        VerifyIssue383Refusal(SalesLine, 1033, 'lineNo', 'The line is a drop shipment or special order line.', ReservableEnglish(), 'Choose a line that is not a drop shipment or special order.');
        VerifyIssue383Refusal(SalesLine, 1039, 'lineNo', 'Línan er bein afhending eða sérpöntunarlína.', ReservableIcelandic(), 'Veldu línu sem er hvorki bein afhending né sérpöntun.');
        Cleanup(SalesHeader, Item."No.");
        Purchasing.Delete(true);
    end;

    local procedure VerifyIssue383Never(OnItem: Boolean)
    var
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
    begin
        EnableReservations();
        CreateStockedItem(Item, Item.Reserve::Optional, 5);
        CreateSalesLine(SalesHeader, SalesLine, Item."No.", 1);
        if OnItem then begin
            Item.Find();
            Item.Validate(Reserve, Item.Reserve::Never);
            Item.Modify(true);
        end else begin
            SalesLine.Validate(Reserve, SalesLine.Reserve::Never);
            SalesLine.Modify(true);
        end;
        VerifyIssue383Refusal(SalesLine, 1033, 'lineNo', 'Reserve is set to Never for item ' + Item."No." + ' or for the line.', ReservableEnglish(), 'Change the item''s Reserve setting or reserve manually.');
        VerifyIssue383Refusal(SalesLine, 1039, 'lineNo', 'Frátekning er stillt á Aldrei fyrir vöru ' + Item."No." + ' eða línuna.', ReservableIcelandic(), 'Breyttu stillingunni Frátekning á vörunni eða taktu frá handvirkt.');
        Cleanup(SalesHeader, Item."No.");
    end;

    local procedure VerifyIssue383Refusal(SalesLine: Record "Sales Line"; LanguageId: Integer; Parameter: Text; ErrorText: Text; Expected: Text; NextStep: Text)
    var
        ResponseJson: JsonObject;
    begin
        CallIssue383(SalesLine, LanguageId, ResponseJson);
        Assert.AreEqual('PreconditionFailed', ReadText(ResponseJson, 'code'), ReadText(ResponseJson, 'error'));
        Assert.AreEqual(ErrorText, ReadText(ResponseJson, 'error'), 'error');
        Assert.AreEqual(Parameter, ReadText(ResponseJson, 'parameter'), 'parameter');
        Assert.AreEqual(Expected, ReadText(ResponseJson, 'expected'), 'expected');
        Assert.AreEqual(NextStep, ReadText(ResponseJson, 'nextStep'), 'nextStep');
        SalesLine.CalcFields("Reserved Quantity");
        Assert.AreEqual(0, SalesLine."Reserved Quantity", 'nothing written');
    end;

    local procedure CallIssue383(SalesLine: Record "Sales Line"; LanguageId: Integer; var ResponseJson: JsonObject)
    var
        MessageHelper: Codeunit "Transfer Order Test Helper";
        RequestJson: JsonObject;
    begin
        RequestJson.Add('systemId', Format(SalesLine.SystemId, 0, 4));
        MessageHelper.ProcessMessage("Message Type ori"::"Inventory.Reservation.AutoReserve", RequestJson, LanguageId, ResponseJson);
    end;

    local procedure ReservableEnglish(): Text
    begin
        exit('a reservable item line on a sales order');
    end;

    local procedure ReservableIcelandic(): Text
    begin
        exit('vörulína á sölupöntun sem má taka frá');
    end;

    local procedure EnableReservations()
    var
        InventorySetup: Record "Inventory Setup ori";
    begin
        if not InventorySetup.Get() then
            InventorySetup.InsertIfNotExists();
        if InventorySetup.Reservations then
            exit;
        InventorySetup.Validate(Reservations, true);
        InventorySetup.Modify(true);
    end;

    local procedure CreateStockedItem(var Item: Record Item; ReserveMethod: Enum "Reserve Method"; Qty: Decimal)
    var
        ItemJournalTemplate: Record "Item Journal Template";
        ItemJournalBatch: Record "Item Journal Batch";
        ItemJournalLine: Record "Item Journal Line";
    begin
        LibraryInventory.CreateItem(Item);
        Item.Validate(Reserve, ReserveMethod);
        Item.Modify(true);
        LibraryInventory.SelectItemJournalTemplateName(ItemJournalTemplate, ItemJournalTemplate.Type::Item);
        LibraryInventory.SelectItemJournalBatchName(ItemJournalBatch, ItemJournalTemplate.Type::Item, ItemJournalTemplate.Name);
        LibraryInventory.ClearItemJournal(ItemJournalTemplate, ItemJournalBatch);
        LibraryInventory.CreateItemJournalLine(ItemJournalLine, ItemJournalTemplate.Name, ItemJournalBatch.Name, "Item Ledger Entry Type"::"Positive Adjmt.", Item."No.", Qty);
        LibraryInventory.PostItemJournalLine(ItemJournalTemplate.Name, ItemJournalBatch.Name);
    end;

    local procedure CreateSalesLine(var SalesHeader: Record "Sales Header"; var SalesLine: Record "Sales Line"; ItemNo: Code[20]; Qty: Decimal)
    begin
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Order, '');
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, ItemNo, Qty);
    end;

    local procedure LineRequest(SalesLine: Record "Sales Line") RequestJson: JsonObject
    begin
        RequestJson.Add('documentType', 'Order');
        RequestJson.Add('documentNo', SalesLine."Document No.");
        RequestJson.Add('lineNo', SalesLine."Line No.");
    end;

    local procedure CallAuto(RequestJson: JsonObject) ResponseJson: JsonObject
    var
        Library: Codeunit "Inventory Test Library ori";
    begin
        ResponseJson := Library.ExecuteType("Message Type ori"::"Inventory.Reservation.AutoReserve", '', RequestJson, false);
    end;

    local procedure CountReservations(ItemNo: Code[20]): Integer
    var
        ReservationEntry: Record "Reservation Entry";
    begin
        ReservationEntry.SetRange("Item No.", ItemNo);
        ReservationEntry.SetRange("Reservation Status", ReservationEntry."Reservation Status"::Reservation);
        exit(ReservationEntry.Count());
    end;

    local procedure Cleanup(var SalesHeader: Record "Sales Header"; ItemNo: Code[20])
    var
        ReservationEntry: Record "Reservation Entry";
    begin
        ReservationEntry.SetRange("Item No.", ItemNo);
        ReservationEntry.DeleteAll(true);
        if SalesHeader.Get(SalesHeader."Document Type", SalesHeader."No.") then
            SalesHeader.Delete(true);
    end;

    local procedure ReadText(ResponseJson: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if not ResponseJson.Get(KeyName, Token) then
            exit('');
        if not Token.IsValue() then
            exit('');
        exit(Token.AsValue().AsText());
    end;

    local procedure ReadDecimal(ResponseJson: JsonObject; KeyName: Text): Decimal
    var
        Result: Decimal;
    begin
        if Evaluate(Result, ReadText(ResponseJson, KeyName), 9) then
            exit(Result);
        exit(0);
    end;

    local procedure ReadBoolean(ResponseJson: JsonObject; KeyName: Text): Boolean
    var
        Token: JsonToken;
    begin
        if not ResponseJson.Get(KeyName, Token) then
            exit(false);
        if not Token.IsValue() then
            exit(false);
        exit(Token.AsValue().AsBoolean());
    end;

    local procedure ReadArray(ResponseJson: JsonObject; KeyName: Text): JsonArray
    var
        Token: JsonToken;
        Empty: JsonArray;
    begin
        if not ResponseJson.Get(KeyName, Token) then
            exit(Empty);
        if not Token.IsArray() then
            exit(Empty);
        exit(Token.AsArray());
    end;
}
