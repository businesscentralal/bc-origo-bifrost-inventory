namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.VAT.Setup;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Tracking;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Microsoft.Sales.History;
using Microsoft.Utilities;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>
/// Sales.ReturnOrder.CreateFromPosted (inventory#136).
/// </summary>
codeunit 96991 "Sales Ret. Ord. Post. Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;
    EventSubscriberInstance = Manual;

    var
        Assert: Codeunit "Library Assert";
        LibraryInventory: Codeunit "Library - Inventory";
        LibrarySales: Codeunit "Library - Sales";
        LibraryERM: Codeunit "Library - ERM";
        LibraryItemTracking: Codeunit "Library - Item Tracking";
        LanguageDuringCopy: Integer;
        ChangeCopiedQuantity: Boolean;
        LotTok: Label 'LOT364', Locked = true;

    [Test]
    procedure NewReturnOrder_FromInvoiceLine_SetsApplFromItemEntry()
    var
        Customer: Record Customer;
        ReturnOrder: Record "Sales Header";
        ReturnLine: Record "Sales Line";
        InvoiceNo: Code[20];
        ResponseJson: JsonObject;
        AddedLines: JsonArray;
        AddedLine: JsonObject;
    begin
        // [GIVEN] A customer with a posted invoice for 5 pieces of an item
        LibrarySales.CreateCustomer(Customer);
        InvoiceNo := ShipAndInvoice(Customer."No.", 5);

        // [WHEN] A new return order is requested for 2 pieces of that invoice line
        ResponseJson := Execute(NewRequest('ReturnOrder', Customer."No.", 'Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 2));

        // [THEN] The return order exists with one item line of 2 pieces that is applied from the original item entry
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'status');
        Assert.AreEqual('ReturnOrder', ReadText(ResponseJson, 'documentType'), 'documentType');
        Assert.IsTrue(ReadBoolean(ResponseJson, 'created'), 'created');
        ReturnOrder.Get(ReturnOrder."Document Type"::"Return Order", ReadText(ResponseJson, 'documentNo'));
        Assert.AreEqual(Customer."No.", ReturnOrder."Sell-to Customer No.", 'customer');
        ReturnLine.SetRange("Document Type", ReturnOrder."Document Type");
        ReturnLine.SetRange("Document No.", ReturnOrder."No.");
        ReturnLine.SetRange(Type, ReturnLine.Type::Item);
        ReturnLine.FindFirst();
        Assert.AreEqual(2, ReturnLine.Quantity, 'quantity');
        Assert.AreNotEqual(0, ReturnLine."Appl.-from Item Entry", 'Appl.-from Item Entry is set');
        AddedLines := ReadArray(ResponseJson, 'lines');
        Assert.AreEqual(ReadInteger(ResponseJson, 'addedCount'), AddedLines.Count(), 'addedCount matches lines');
        AddedLine := ItemLineOf(AddedLines);
        Assert.AreEqual(ReturnLine."Appl.-from Item Entry", ReadInteger(AddedLine, 'applFromItemEntryNo'), 'answer carries the applied entry');
    end;

    [Test]
    procedure ExistingCreditMemo_FromShipmentLine_AddsLines()
    var
        Customer: Record Customer;
        CreditMemo: Record "Sales Header";
        CreditLine: Record "Sales Line";
        ShipmentNo: Code[20];
        ResponseJson: JsonObject;
    begin
        // [GIVEN] A shipped, not invoiced order and an empty open credit memo of the customer
        LibrarySales.CreateCustomer(Customer);
        ShipmentNo := ShipOnly(Customer."No.", 4);
        LibrarySales.CreateSalesHeader(CreditMemo, CreditMemo."Document Type"::"Credit Memo", Customer."No.");

        // [WHEN] One piece of the shipment line is reversed into that credit memo
        ResponseJson := Execute(ExistingRequest('CreditMemo', CreditMemo."No.", 'Shipment', ShipmentNo, ItemLineNoOfShipment(ShipmentNo), 1));

        // [THEN] The credit memo got the line, was not created by the call, and the item entry link is set
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'status');
        Assert.IsFalse(ReadBoolean(ResponseJson, 'created'), 'created');
        Assert.AreEqual(CreditMemo."No.", ReadText(ResponseJson, 'documentNo'), 'documentNo');
        CreditLine.SetRange("Document Type", CreditMemo."Document Type");
        CreditLine.SetRange("Document No.", CreditMemo."No.");
        CreditLine.SetRange(Type, CreditLine.Type::Item);
        CreditLine.FindFirst();
        Assert.AreEqual(1, CreditLine.Quantity, 'quantity');
        Assert.AreNotEqual(0, CreditLine."Appl.-from Item Entry", 'Appl.-from Item Entry is set');
    end;

    [Test]
    procedure QuantityAboveRemaining_ReturnsInvalidLineAndCreatesNothing()
    var
        Customer: Record Customer;
        InvoiceNo: Code[20];
        ResponseJson: JsonObject;
    begin
        // [GIVEN] A posted invoice line of 3 pieces
        LibrarySales.CreateCustomer(Customer);
        InvoiceNo := ShipAndInvoice(Customer."No.", 3);

        // [WHEN] 4 pieces are requested
        ResponseJson := Execute(NewRequest('ReturnOrder', Customer."No.", 'Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 4));

        // [THEN] The call is refused with InvalidLine and a next step, and no document was created
        Assert.AreEqual('InvalidLine', ReadText(ResponseJson, 'code'), 'code');
        Assert.AreNotEqual('', ReadText(ResponseJson, 'nextStep'), 'nextStep');
        Assert.AreEqual(0, CountDocuments(Customer."No."), 'nothing created');
    end;

    [Test]
    procedure SameLineTwice_AddsUpAndIsRefusedAboveRemaining()
    var
        Customer: Record Customer;
        InvoiceNo: Code[20];
        LineNo: Integer;
        Request: JsonObject;
        Lines: JsonArray;
        ResponseJson: JsonObject;
    begin
        // [GIVEN] A posted invoice line of 3 pieces, requested as 2 + 2 in one request
        LibrarySales.CreateCustomer(Customer);
        InvoiceNo := ShipAndInvoice(Customer."No.", 3);
        LineNo := ItemLineNoOfInvoice(InvoiceNo);
        Lines.Add(LineJson('Invoice', InvoiceNo, LineNo, 2));
        Lines.Add(LineJson('Invoice', InvoiceNo, LineNo, 2));
        Request.Add('documentType', 'ReturnOrder');
        Request.Add('customerNo', Customer."No.");
        Request.Add('lines', Lines);

        // [WHEN] / [THEN] The sum 4 is above the 3 left to reverse
        ResponseJson := Execute(Request);
        Assert.AreEqual('InvalidLine', ReadText(ResponseJson, 'code'), 'code');
        Assert.AreEqual(0, CountDocuments(Customer."No."), 'nothing created');

        // [WHEN] Exactly the remaining 3 pieces are requested as 1 + 2
        Clear(Lines);
        Lines.Add(LineJson('Invoice', InvoiceNo, LineNo, 1));
        Lines.Add(LineJson('Invoice', InvoiceNo, LineNo, 2));
        Clear(Request);
        Request.Add('documentType', 'ReturnOrder');
        Request.Add('customerNo', Customer."No.");
        Request.Add('lines', Lines);
        ResponseJson := Execute(Request);

        // [THEN] The return order is created
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'status');
        Assert.AreEqual(1, CountDocuments(Customer."No."), 'one document');
    end;

    [Test]
    procedure LineOfOtherCustomer_ReturnsInvalidLine()
    var
        Customer: Record Customer;
        OtherCustomer: Record Customer;
        InvoiceNo: Code[20];
        ResponseJson: JsonObject;
    begin
        // [GIVEN] A posted invoice of another customer
        LibrarySales.CreateCustomer(Customer);
        LibrarySales.CreateCustomer(OtherCustomer);
        InvoiceNo := ShipAndInvoice(OtherCustomer."No.", 2);

        // [WHEN] Its line is requested for a return order of the first customer
        ResponseJson := Execute(NewRequest('ReturnOrder', Customer."No.", 'Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 1));

        // [THEN] The call is refused with InvalidLine and nothing is created
        Assert.AreEqual('InvalidLine', ReadText(ResponseJson, 'code'), 'code');
        Assert.AreNotEqual('', ReadText(ResponseJson, 'nextStep'), 'nextStep');
        Assert.AreEqual(0, CountDocuments(Customer."No."), 'nothing created');
    end;

    [Test]
    procedure ReleasedReturnOrder_ReturnsPreconditionFailed()
    var
        Customer: Record Customer;
        ReturnOrder: Record "Sales Header";
        InvoiceNo: Code[20];
        ResponseJson: JsonObject;
    begin
        // [GIVEN] A released return order and a posted invoice line
        LibrarySales.CreateCustomer(Customer);
        InvoiceNo := ShipAndInvoice(Customer."No.", 2);
        LibrarySales.CreateSalesHeader(ReturnOrder, ReturnOrder."Document Type"::"Return Order", Customer."No.");
        ReturnOrder.Status := ReturnOrder.Status::Released;
        ReturnOrder.Modify();

        // [WHEN] The line is requested for that document
        ResponseJson := Execute(ExistingRequest('ReturnOrder', ReturnOrder."No.", 'Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 1));

        // [THEN] PreconditionFailed points to Sales.Document.Reopen
        Assert.AreEqual('PreconditionFailed', ReadText(ResponseJson, 'code'), 'code');
        Assert.AreNotEqual(0, StrPos(ReadText(ResponseJson, 'nextStep'), 'Sales.Document.Reopen'), 'nextStep');
    end;

    [Test]
    procedure InvalidRequests_ReturnCodedRefusals()
    var
        Customer: Record Customer;
        ReturnOrder: Record "Sales Header";
        InvoiceNo: Code[20];
        LineNo: Integer;
        Request: JsonObject;
        Lines: JsonArray;
        BadLine: JsonObject;
    begin
        LibrarySales.CreateCustomer(Customer);
        InvoiceNo := ShipAndInvoice(Customer."No.", 2);
        LineNo := ItemLineNoOfInvoice(InvoiceNo);
        LibrarySales.CreateSalesHeader(ReturnOrder, ReturnOrder."Document Type"::"Return Order", Customer."No.");

        // [THEN] No documentType
        Request.Add('customerNo', Customer."No.");
        Request.Add('lines', OneLine('Invoice', InvoiceNo, LineNo, 1));
        AssertRefusal(Request, 'MissingParameter');
        // [THEN] Unknown documentType
        Clear(Request);
        Request.Add('documentType', 'Order');
        Request.Add('customerNo', Customer."No.");
        Request.Add('lines', OneLine('Invoice', InvoiceNo, LineNo, 1));
        AssertRefusal(Request, 'InvalidParameter');
        // [THEN] No lines
        Clear(Request);
        Request.Add('documentType', 'ReturnOrder');
        Request.Add('customerNo', Customer."No.");
        AssertRefusal(Request, 'MissingParameter');
        // [THEN] Empty lines
        Request.Add('lines', Lines);
        AssertRefusal(Request, 'InvalidParameterFormat');
        // [THEN] New document without customerNo
        Clear(Request);
        Request.Add('documentType', 'ReturnOrder');
        Request.Add('lines', OneLine('Invoice', InvoiceNo, LineNo, 1));
        AssertRefusal(Request, 'MissingParameter');
        // [THEN] Both identifiers
        Clear(Request);
        Request.Add('documentType', 'ReturnOrder');
        Request.Add('documentNo', ReturnOrder."No.");
        Request.Add('systemId', Format(ReturnOrder.SystemId, 0, 4));
        Request.Add('lines', OneLine('Invoice', InvoiceNo, LineNo, 1));
        AssertRefusal(Request, 'ConflictingIdentifiers');
        // [THEN] Unknown top-level key
        Clear(Request);
        Request.Add('documentType', 'ReturnOrder');
        Request.Add('customerNo', Customer."No.");
        Request.Add('invoiceNo', InvoiceNo);
        Request.Add('lines', OneLine('Invoice', InvoiceNo, LineNo, 1));
        AssertRefusal(Request, 'UnknownParameter');
        // [THEN] Unknown line key, missing line key, wrong line value types, unknown source
        AssertRefusal(NewRequestWithLine(Customer."No.", LineWith('Invoice', InvoiceNo, LineNo, 1, 'extra')), 'UnknownParameter');
        Clear(BadLine);
        BadLine.Add('source', 'Invoice');
        BadLine.Add('documentNo', InvoiceNo);
        BadLine.Add('quantity', 1);
        AssertRefusal(NewRequestWithLine(Customer."No.", BadLine), 'MissingParameter');
        Clear(BadLine);
        BadLine.Add('source', 'Invoice');
        BadLine.Add('documentNo', InvoiceNo);
        BadLine.Add('lineNo', LineNo);
        BadLine.Add('quantity', 'two');
        AssertRefusal(NewRequestWithLine(Customer."No.", BadLine), 'InvalidParameterFormat');
        Clear(BadLine);
        BadLine.Add('source', 'Invoice');
        BadLine.Add('documentNo', InvoiceNo);
        BadLine.Add('lineNo', LineNo);
        BadLine.Add('quantity', 0);
        AssertRefusal(NewRequestWithLine(Customer."No.", BadLine), 'InvalidParameterFormat');
        AssertRefusal(NewRequestWithLine(Customer."No.", LineJson('CreditMemo', InvoiceNo, LineNo, 1)), 'InvalidParameter');
        // [THEN] Unknown posted line, unknown existing document, unknown customer
        AssertRefusal(NewRequestWithLine(Customer."No.", LineJson('Invoice', InvoiceNo, 99999, 1)), 'RecordNotFound');
        AssertRefusal(ExistingRequest('ReturnOrder', 'MISSING-RO', 'Invoice', InvoiceNo, LineNo, 1), 'RecordNotFound');
        AssertRefusal(NewRequest('ReturnOrder', 'MISSING-CUST', 'Invoice', InvoiceNo, LineNo, 1), 'InvalidParameter');
        Assert.AreEqual(1, CountDocuments(Customer."No."), 'only the prepared return order exists');
    end;

    [Test]
    procedure Help_IsBilingual()
    var
        MessageType: Enum "Message Type ori";
        Discovery: Interface "Msg Discovery ori";
        Contract: Interface "Msg Contract ori";
        Effect: JsonObject;
        Token: JsonToken;
        EnglishOverview: Text;
        IcelandicOverview: Text;
        EnglishSelection: Text;
        IcelandicSelection: Text;
        EnglishError: Text;
        IcelandicError: Text;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] The registered type, named with three dot-separated parts
        MessageType := "Message Type ori"::"Sales.ReturnOrder.CreateFromPosted";
        Assert.AreEqual(3, Format(MessageType).Split('.').Count(), 'three-part name');
        Discovery := MessageType;
        Contract := MessageType;
        PreviousLanguage := GlobalLanguage();

        // [WHEN] Help and one refusal are read in en-US and is-IS
        GlobalLanguage(1033);
        Contract.GetOverview(EnglishOverview);
        EnglishSelection := Discovery.GetSelectionDescription();
        EnglishError := ErrorHelpText();
        GlobalLanguage(1039);
        Contract.GetOverview(IcelandicOverview);
        IcelandicSelection := Discovery.GetSelectionDescription();
        IcelandicError := ErrorHelpText();
        GlobalLanguage(PreviousLanguage);

        // [THEN] The texts differ by language and the effect is a non-posting write
        Assert.AreNotEqual(EnglishOverview, IcelandicOverview, 'overview is translated');
        Assert.AreNotEqual(EnglishSelection, IcelandicSelection, 'selection is translated');
        Assert.AreNotEqual('', EnglishError, 'English error help');
        Assert.AreNotEqual(EnglishError, IcelandicError, 'error help is translated');
        Contract.GetEffect(Effect);
        Effect.Get('effect', Token);
        Assert.AreEqual('write', Token.AsValue().AsText(), 'effect');
        Effect.Get('posts', Token);
        Assert.IsFalse(Token.AsValue().AsBoolean(), 'posts');
    end;

    [Test]
    procedure SplitInvoice_CreditMemoOfTwo_PostsTwo()
    begin
        // [SCENARIO #364] Two of ten pieces shipped as 4 + 6 are credited as two pieces, 360 net and 450 with VAT
        VerifySplitReturn('CreditMemo', 'Invoice', false, 2, 1033);
    end;

    [Test]
    procedure SplitInvoice_ReturnOrderOfTwo_PostsTwo_Icelandic()
    begin
        VerifySplitReturn('ReturnOrder', 'Invoice', false, 2, 1039);
    end;

    [Test]
    procedure SplitInvoice_OfFive_CrossesTheShipments()
    begin
        VerifySplitReturn('CreditMemo', 'Invoice', false, 5, 1039);
    end;

    [Test]
    procedure SplitInvoice_OfAllTen_ReturnsTen()
    begin
        VerifySplitReturn('ReturnOrder', 'Invoice', false, 10, 1033);
    end;

    [Test]
    procedure SplitInvoiceWithLot_CreditMemoOfTwo_PostsTwo()
    begin
        VerifySplitReturn('CreditMemo', 'Invoice', true, 2, 1033);
    end;

    [Test]
    procedure SplitInvoiceWithLot_CreditMemoOfTwo_PostsTwo_Icelandic()
    begin
        VerifySplitReturn('CreditMemo', 'Invoice', true, 2, 1039);
    end;

    [Test]
    procedure SplitInvoiceWithLot_ReturnOrderOfFive_CrossesTheShipments()
    begin
        VerifySplitReturn('ReturnOrder', 'Invoice', true, 5, 1033);
    end;

    [Test]
    procedure Shipment_CreditMemoOfTwo_PostsTwo()
    begin
        VerifySplitReturn('CreditMemo', 'Shipment', false, 2, 1039);
    end;

    [Test]
    procedure Shipment_ReturnOrderOfTwo_PostsTwo()
    begin
        VerifySplitReturn('ReturnOrder', 'Shipment', false, 2, 1033);
    end;

    [Test]
    procedure ShipmentWithLot_CreditMemoOfTwo_PostsTwo()
    begin
        VerifySplitReturn('CreditMemo', 'Shipment', true, 2, 1033);
    end;

    [Test]
    procedure ShipmentWithLot_ReturnOrderOfTwo_PostsTwo_Icelandic()
    begin
        VerifySplitReturn('ReturnOrder', 'Shipment', true, 2, 1039);
    end;

    [Test]
    procedure PartOfSingleShipment_KeepsDiscountsInProportion()
    var
        Customer: Record Customer;
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        Lines: JsonArray;
        InvoiceNo: Code[20];
        Net: Decimal;
        InclVAT: Decimal;
    begin
        // [GIVEN] Ten pieces at 200 with 10% line discount and 100 invoice discount, shipped at once and invoiced: net 1700
        CreateCustomerAndItem(Customer, Item, false);
        CreateDiscountedOrder(SalesHeader, Customer, Item, Item."Base Unit of Measure", 10, 100);
        InvoiceNo := PostedInvoiceOf(SalesHeader);

        // [WHEN] Two pieces are credited
        Lines.Add(LineJson('Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 2));
        CreateAndGet(SalesHeader, 'CreditMemo', Customer."No.", Lines);

        // [THEN] The draft and the posted credit memo hold two pieces: 400 - 40 - 20 = 340 net
        VerifyDraft(SalesHeader, Item."No.", 2, 2);
        PostReturn(SalesHeader, Net, InclVAT);
        Assert.AreEqual(340, Net, 'net');
        Assert.AreEqual(425, InclVAT, 'including VAT');
    end;

    [Test]
    procedure SplitInvoiceWithInvoiceDiscount_KeepsDiscountInProportion()
    begin
        VerifyInvoiceDiscountOnSplit(false);
    end;

    [Test]
    procedure SplitInvoiceWithLotAndInvoiceDiscount_KeepsDiscountInProportion()
    begin
        VerifyInvoiceDiscountOnSplit(true);
    end;

    [Test]
    procedure SeveralLinesOfSameItem_EachKeepsItsQuantityAndDiscount()
    var
        Customer: Record Customer;
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        Lines: JsonArray;
        FirstInvoiceNo: Code[20];
        SecondInvoiceNo: Code[20];
        ShipmentNo: Code[20];
        Net: Decimal;
        InclVAT: Decimal;
    begin
        // [GIVEN] Three orders of ten pieces with one lot: 100 invoice discount and 4 + 6, no invoice discount and 4 + 6, and 3 shipped only
        CreateCustomerAndItem(Customer, Item, true);
        CreateDiscountedOrder(SalesHeader, Customer, Item, Item."Base Unit of Measure", 10, 100);
        ShipPart(SalesHeader, 4);
        FirstInvoiceNo := PostedInvoiceOf(SalesHeader);
        CreateDiscountedOrder(SalesHeader, Customer, Item, Item."Base Unit of Measure", 10, 0);
        ShipPart(SalesHeader, 4);
        SecondInvoiceNo := PostedInvoiceOf(SalesHeader);
        CreateDiscountedOrder(SalesHeader, Customer, Item, Item."Base Unit of Measure", 10, 0);
        ShipmentNo := ShipPart(SalesHeader, 3);

        // [WHEN] 5, 7 and 1 pieces are credited in one request
        Lines.Add(LineJson('Invoice', FirstInvoiceNo, ItemLineNoOfInvoice(FirstInvoiceNo), 5));
        Lines.Add(LineJson('Shipment', ShipmentNo, ItemLineNoOfShipment(ShipmentNo), 1));
        Lines.Add(LineJson('Invoice', SecondInvoiceNo, ItemLineNoOfInvoice(SecondInvoiceNo), 7));
        CreateAndGet(SalesHeader, 'CreditMemo', Customer."No.", Lines);

        // [THEN] 13 pieces: 850 + 1260 + 180 net
        VerifyDraft(SalesHeader, Item."No.", 13, 13);
        VerifyCostLinks(SalesHeader, Item."No.", true, 13);
        PostReturn(SalesHeader, Net, InclVAT);
        Assert.AreEqual(2290, Net, 'net');
        Assert.AreEqual(2862.5, InclVAT, 'including VAT');
    end;

    [Test]
    procedure RestrictedUser_ReturnsPartOfSplitInvoice()
    var
        Customer: Record Customer;
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        LibraryLowerPermissions: Codeunit "Library - Lower Permissions";
        Lines: JsonArray;
        InvoiceNo: Code[20];
    begin
        // [GIVEN] The 4 + 6 invoice with an invoice discount, and a user with the Bifrost write set and the sales document sets only
        CreateCustomerAndItem(Customer, Item, false);
        CreateDiscountedOrder(SalesHeader, Customer, Item, Item."Base Unit of Measure", 10, 100);
        ShipPart(SalesHeader, 4);
        InvoiceNo := PostedInvoiceOf(SalesHeader);
        Lines.Add(LineJson('Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 5));
        LibraryLowerPermissions.SetOutsideO365Scope();
        LibraryLowerPermissions.SetExactPermissionSet('BIFROST Full ori');
        LibraryLowerPermissions.AddPermissionSet('D365 BASIC');
        LibraryLowerPermissions.AddPermissionSet('D365 SALES DOC, EDIT');

        // [WHEN] / [THEN] The return order is created with five pieces
        CreateAndGet(SalesHeader, 'ReturnOrder', Customer."No.", Lines);
        VerifyDraft(SalesHeader, Item."No.", 5, 5);
    end;

    [Test]
    procedure OtherUnitOfMeasure_ReturnsRequestedBaseQuantity()
    var
        Customer: Record Customer;
        Item: Record Item;
        ItemUnitOfMeasure: Record "Item Unit of Measure";
        SalesHeader: Record "Sales Header";
        Lines: JsonArray;
        InvoiceNo: Code[20];
        StockBefore: Decimal;
        Net: Decimal;
        InclVAT: Decimal;
    begin
        // [GIVEN] Ten boxes of 12 pieces shipped as 4 + 6 boxes and invoiced
        CreateCustomerAndItem(Customer, Item, false);
        LibraryInventory.CreateItemUnitOfMeasureCode(ItemUnitOfMeasure, Item."No.", 12);
        CreateDiscountedOrder(SalesHeader, Customer, Item, ItemUnitOfMeasure.Code, 10, 0);
        ShipPart(SalesHeader, 4);
        InvoiceNo := PostedInvoiceOf(SalesHeader);
        StockBefore := StockOf(Item."No.");

        // [WHEN] Two boxes are credited
        Lines.Add(LineJson('Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 2));
        CreateAndGet(SalesHeader, 'CreditMemo', Customer."No.", Lines);

        // [THEN] Two boxes, 24 pieces, come back
        VerifyDraft(SalesHeader, Item."No.", 2, 24);
        PostReturn(SalesHeader, Net, InclVAT);
        Assert.AreEqual(360, Net, 'net');
        Assert.AreEqual(24, StockOf(Item."No.") - StockBefore, 'pieces returned to stock');
    end;

    [Test]
    procedure RoundedUnitOfMeasure_AllThatIsLeftCanBeReturned()
    var
        Customer: Record Customer;
        Item: Record Item;
        ItemUnitOfMeasure: Record "Item Unit of Measure";
        SalesHeader: Record "Sales Header";
        Lines: JsonArray;
        InvoiceNo: Code[20];
        Net: Decimal;
        InclVAT: Decimal;
    begin
        // [GIVEN] One unit of 3 pieces, invoiced; a third of it (0.33333, 0.99999 pieces) is already returned
        CreateCustomerAndItem(Customer, Item, false);
        LibraryInventory.CreateItemUnitOfMeasureCode(ItemUnitOfMeasure, Item."No.", 3);
        CreateDiscountedOrder(SalesHeader, Customer, Item, ItemUnitOfMeasure.Code, 1, 0);
        InvoiceNo := PostedInvoiceOf(SalesHeader);
        Lines.Add(LineJson('Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 0.33333));
        CreateAndGet(SalesHeader, 'CreditMemo', Customer."No.", Lines);
        VerifyDraft(SalesHeader, Item."No.", 0.33333, 0.99999);
        PostReturn(SalesHeader, Net, InclVAT);

        // [WHEN] All that is left is requested
        Clear(Lines);
        Lines.Add(LineJson('Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 0.66667));
        CreateAndGet(SalesHeader, 'CreditMemo', Customer."No.", Lines);

        // [THEN] The rest of the base quantity is taken, not more
        VerifyDraft(SalesHeader, Item."No.", 0.66667, 2.00001);
    end;

    [Test]
    procedure SameSplitLineTwice_ReturnsTheSum()
    var
        Customer: Record Customer;
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        Lines: JsonArray;
        InvoiceNo: Code[20];
        ShipmentNo: Code[20];
        Net: Decimal;
        InclVAT: Decimal;
    begin
        // [GIVEN] Ten pieces shipped as 4 + 6 and invoiced
        CreateCustomerAndItem(Customer, Item, false);
        CreateDiscountedOrder(SalesHeader, Customer, Item, Item."Base Unit of Measure", 10, 0);
        ShipmentNo := ShipPart(SalesHeader, 4);
        InvoiceNo := PostedInvoiceOf(SalesHeader);

        // [WHEN] The invoice line is sent as 1 + 2
        Lines.Add(LineJson('Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 1));
        Lines.Add(LineJson('Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 2));
        CreateAndGet(SalesHeader, 'CreditMemo', Customer."No.", Lines);

        // [THEN] Three pieces are returned
        VerifyDraft(SalesHeader, Item."No.", 3, 3);
        PostReturn(SalesHeader, Net, InclVAT);
        Assert.AreEqual(540, Net, 'net');

        // [WHEN] The shipment line, of which one piece is left, is refused for 1 + 1 and accepted for 1
        Clear(Lines);
        Lines.Add(LineJson('Shipment', ShipmentNo, ItemLineNoOfShipment(ShipmentNo), 1));
        CreateAndGet(SalesHeader, 'ReturnOrder', Customer."No.", Lines);
        VerifyDraft(SalesHeader, Item."No.", 1, 1);
        Lines.Add(LineJson('Shipment', ShipmentNo, ItemLineNoOfShipment(ShipmentNo), 1));
        Assert.AreEqual('InvalidLine', ReadText(Execute(RequestWithLines('ReturnOrder', Customer."No.", Lines)), 'code'), 'one piece is left');
    end;

    [Test]
    procedure CopiedQuantityDiffers_RefusedAndNothingCreatedOrChanged()
    var
        Customer: Record Customer;
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        CreditMemo: Record "Sales Header";
        SalesLine: Record "Sales Line";
        InvoiceNo: Code[20];
        EnglishError: Text;
        IcelandicError: Text;
    begin
        // [GIVEN] A split invoice, an open credit memo without lines, and an extension that changes the copied quantity
        CreateCustomerAndItem(Customer, Item, false);
        CreateDiscountedOrder(SalesHeader, Customer, Item, Item."Base Unit of Measure", 10, 0);
        ShipPart(SalesHeader, 4);
        InvoiceNo := PostedInvoiceOf(SalesHeader);
        LibrarySales.CreateSalesHeader(CreditMemo, CreditMemo."Document Type"::"Credit Memo", Customer."No.");
        ChangeCopiedQuantity := true;
        BindSubscription(this);

        // [WHEN] A new document is requested in English and lines for the open credit memo in Icelandic
        EnglishError := RefusedCopyError(NewRequest('ReturnOrder', Customer."No.", 'Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 2), 1033);
        IcelandicError := RefusedCopyError(ExistingRequest('CreditMemo', CreditMemo."No.", 'Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 2), 1039);
        UnbindSubscription(this);

        // [THEN] Both are refused in the language of the caller; no document and no line remains
        Assert.IsTrue(EnglishError.StartsWith('The quantity of item ' + Item."No."), EnglishError);
        Assert.IsTrue(IcelandicError.StartsWith('Magn vöru ' + Item."No."), IcelandicError);
        Assert.AreEqual(1, CountDocuments(Customer."No."), 'only the open credit memo');
        SalesLine.SetRange("Document Type", CreditMemo."Document Type");
        SalesLine.SetRange("Document No.", CreditMemo."No.");
        Assert.RecordIsEmpty(SalesLine);
    end;

    [Test]
    procedure Issue420_InvoiceLineRefusals_NameTheInvoiceInBothLanguages()
    begin
        VerifyLineRefusals('Invoice', 'Posted Invoice', 'bókuðum reikningi');
    end;

    [Test]
    procedure Issue420_ShipmentLineRefusals_NameTheShipmentInBothLanguages()
    begin
        VerifyLineRefusals('Shipment', 'Posted Shipment', 'bókaðri afhendingu');
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Copy Document Mgt.", OnBeforeInsertToSalesLine, '', false, false)]
    local procedure OnCopiedLine(var ToSalesLine: Record "Sales Line")
    begin
        LanguageDuringCopy := GlobalLanguage();
        if ChangeCopiedQuantity and (ToSalesLine.Type = ToSalesLine.Type::Item) then begin
            ToSalesLine.Quantity += 1;
            ToSalesLine."Quantity (Base)" += 1;
        end;
    end;

    /// <summary>All four refusals that name the posted document, with the whole sentence in English and Icelandic.</summary>
    local procedure VerifyLineRefusals(Source: Text; English: Text; Icelandic: Text)
    var
        Customer: Record Customer;
        OtherCustomer: Record Customer;
        SalesHeader: Record "Sales Header";
        TextLine: Record "Sales Line";
        DocumentNo: Code[20];
        ItemLineNo: Integer;
        TextLineNo: Integer;
        UnknownNo: Text;
        EnglishStart: Text;
        IcelandicEnd: Text;
        UnknownEnglishTok: Label '%1 %2 line 10000 was not found.', Locked = true;
        UnknownIcelandicTok: Label 'Lína 10000 í %1 %2 fannst ekki.', Locked = true;
        LineEnglishTok: Label '%1 %2 line %3', Locked = true;
        LineIcelandicTok: Label '%1 í %2 %3', Locked = true;
        CustomerEnglishTok: Label ' belongs to customer %1, not to %2 of the document.', Locked = true;
        CustomerIcelandicTok: Label ' tilheyrir viðskiptamanni %1, ekki viðskiptamanni %2 á skjalinu.', Locked = true;
    begin
        // [GIVEN] A posted document of 3 pieces with an extra line without a type, and a second customer
        LibrarySales.CreateCustomer(Customer);
        LibrarySales.CreateCustomer(OtherCustomer);
        CreateOrder(SalesHeader, Customer."No.", 3);
        LibrarySales.CreateSalesLineSimple(TextLine, SalesHeader);
        TextLine.Validate(Type, TextLine.Type::" ");
        TextLine.Validate(Description, 'Issue 420 text line');
        TextLine.Modify(true);
        TextLineNo := TextLine."Line No.";
        if Source = 'Invoice' then begin
            DocumentNo := PostedInvoiceOf(SalesHeader);
            ItemLineNo := ItemLineNoOfInvoice(DocumentNo);
        end else begin
            DocumentNo := LibrarySales.PostSalesDocument(SalesHeader, true, false);
            ItemLineNo := ItemLineNoOfShipment(DocumentNo);
        end;

        // [WHEN] / [THEN] An unknown document
        UnknownNo := 'NOPE420';
        VerifyLineRefusal(
            NewRequest('CreditMemo', Customer."No.", Source, UnknownNo, 10000, 2), 'RecordNotFound', 'lines[0].documentNo', UnknownNo, Source,
            StrSubstNo(UnknownEnglishTok, English, UnknownNo),
            StrSubstNo(UnknownIcelandicTok, Icelandic, UnknownNo));

        // [WHEN] / [THEN] The line without a type
        EnglishStart := StrSubstNo(LineEnglishTok, English, DocumentNo, Format(TextLineNo, 0, 9));
        IcelandicEnd := StrSubstNo(LineIcelandicTok, Format(TextLineNo, 0, 9), Icelandic, DocumentNo);
        VerifyLineRefusal(
            NewRequest('ReturnOrder', Customer."No.", Source, DocumentNo, TextLineNo, 1), 'InvalidLine', 'lines[0].lineNo', Format(TextLineNo, 0, 9), '',
            EnglishStart + ' is a text line without a type and cannot be reversed.',
            'Lína ' + IcelandicEnd + ' er textalína án tegundar og ekki er hægt að bakfæra hana.');

        // [WHEN] / [THEN] A line of another customer
        EnglishStart := StrSubstNo(LineEnglishTok, English, DocumentNo, Format(ItemLineNo, 0, 9));
        IcelandicEnd := StrSubstNo(LineIcelandicTok, Format(ItemLineNo, 0, 9), Icelandic, DocumentNo);
        VerifyLineRefusal(
            NewRequest('ReturnOrder', OtherCustomer."No.", Source, DocumentNo, ItemLineNo, 1), 'InvalidLine', 'lines[0].documentNo', Customer."No.", OtherCustomer."No.",
            EnglishStart + StrSubstNo(CustomerEnglishTok, Customer."No.", OtherCustomer."No."),
            'Lína ' + IcelandicEnd + StrSubstNo(CustomerIcelandicTok, Customer."No.", OtherCustomer."No."));

        // [WHEN] / [THEN] One piece more than what is left to reverse
        VerifyLineRefusal(
            NewRequest('ReturnOrder', Customer."No.", Source, DocumentNo, ItemLineNo, 4), 'InvalidLine', 'lines[0].quantity', '4', '3',
            EnglishStart + ' has 3 left to reverse, but 4 was requested.',
            'Eftir er að bakfæra 3 af línu ' + IcelandicEnd + ' en beðið var um 4.');

        // [THEN] Nothing was created
        Assert.AreEqual(0, CountDocuments(Customer."No."), 'documents of the customer');
        Assert.AreEqual(0, CountDocuments(OtherCustomer."No."), 'documents of the other customer');
    end;

    local procedure VerifyLineRefusal(RequestJson: JsonObject; Code: Text; Parameter: Text; Received: Text; Expected: Text; EnglishError: Text; IcelandicError: Text)
    var
        ResponseJson: JsonObject;
        LanguageId: Integer;
    begin
        foreach LanguageId in LanguagesOfTheTexts() do begin
            ResponseJson := ExecuteInLanguage(RequestJson, LanguageId);
            Assert.AreEqual('Error', ReadText(ResponseJson, 'status'), 'status');
            Assert.AreEqual(Code, ReadText(ResponseJson, 'code'), 'code');
            Assert.AreEqual(Parameter, ReadText(ResponseJson, 'parameter'), 'parameter');
            Assert.AreEqual(Received, ReadText(ResponseJson, 'received'), 'received');
            Assert.AreEqual(Expected, ReadText(ResponseJson, 'expected'), 'expected');
            if LanguageId = 1039 then
                Assert.AreEqual(IcelandicError, ReadText(ResponseJson, 'error'), 'error in Icelandic')
            else
                Assert.AreEqual(EnglishError, ReadText(ResponseJson, 'error'), 'error in English');
        end;
    end;

    local procedure LanguagesOfTheTexts() Languages: List of [Integer]
    begin
        Languages.Add(1033);
        Languages.Add(1039);
    end;

    local procedure RefusedCopyError(RequestJson: JsonObject; LanguageId: Integer): Text
    var
        ResponseJson: JsonObject;
    begin
        ResponseJson := ExecuteInLanguage(RequestJson, LanguageId);
        Assert.AreEqual('Error', ReadText(ResponseJson, 'status'), 'status');
        Assert.AreEqual('BusinessCentralError', ReadText(ResponseJson, 'code'), 'code');
        exit(ReadText(ResponseJson, 'error'));
    end;

    /// <summary>Runs the type as a caller in the given language does; the other Dispatcher entry uses the default language of the setup.</summary>
    local procedure ExecuteInLanguage(RequestJson: JsonObject; LanguageId: Integer) ResponseJson: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
        RequestText: Text;
        ResponseText: Text;
        PreviousLanguage: Integer;
    begin
        RequestJson.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        PreviousLanguage := GlobalLanguage();
        Commit();
        Dispatcher.EnqueueAndProcess(
            "Message Type ori"::"Sales.ReturnOrder.CreateFromPosted", "Message Version ori"::"1.0", '', '', 'application/json', RequestContent, EmptyTaskId, LanguageId,
            MessageId, ResponseContent, ResponseContentType, ResponseTime);
        GlobalLanguage(PreviousLanguage);
        ResponseContent.GetSubText(ResponseText, 1);
        ResponseJson.ReadFrom(ResponseText);
    end;

    /// <summary>
    /// Ten pieces at 200 with 10% line discount and 25% VAT, shipped as 4 + 6 and invoiced. Returns Qty of them from the
    /// invoice line or from the first shipment line, checks the draft, posts it and checks stock and amounts.
    /// </summary>
    local procedure VerifySplitReturn(DocumentType: Text; Source: Text; LotTracked: Boolean; Qty: Decimal; LanguageId: Integer)
    var
        Customer: Record Customer;
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        Lines: JsonArray;
        InvoiceNo: Code[20];
        ShipmentNo: Code[20];
        StockBefore: Decimal;
        Net: Decimal;
        InclVAT: Decimal;
    begin
        CreateCustomerAndItem(Customer, Item, LotTracked);
        CreateDiscountedOrder(SalesHeader, Customer, Item, Item."Base Unit of Measure", 10, 0);
        ShipmentNo := ShipPart(SalesHeader, 4);
        InvoiceNo := PostedInvoiceOf(SalesHeader);
        StockBefore := StockOf(Item."No.");
        if Source = 'Invoice' then
            Lines.Add(LineJson(Source, InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), Qty))
        else
            Lines.Add(LineJson(Source, ShipmentNo, ItemLineNoOfShipment(ShipmentNo), Qty));

        BindSubscription(this);
        GetCreated(SalesHeader, DocumentType, ExecuteInLanguage(RequestWithLines(DocumentType, Customer."No.", Lines), LanguageId));
        UnbindSubscription(this);
        Assert.AreEqual(LanguageId, LanguageDuringCopy, 'language of the call');

        VerifyDraft(SalesHeader, Item."No.", Qty, Qty);
        VerifyCostLinks(SalesHeader, Item."No.", LotTracked, Qty);
        PostReturn(SalesHeader, Net, InclVAT);
        Assert.AreEqual(Qty * 180, Net, 'net');
        Assert.AreEqual(Qty * 225, InclVAT, 'including VAT');
        Assert.AreEqual(Qty, StockOf(Item."No.") - StockBefore, 'returned to stock');
    end;

    local procedure VerifyInvoiceDiscountOnSplit(LotTracked: Boolean)
    var
        Customer: Record Customer;
        Item: Record Item;
        SalesHeader: Record "Sales Header";
        Lines: JsonArray;
        InvoiceNo: Code[20];
        Net: Decimal;
        InclVAT: Decimal;
    begin
        // [GIVEN] The 4 + 6 invoice with 100 invoice discount: net 1700
        CreateCustomerAndItem(Customer, Item, LotTracked);
        CreateDiscountedOrder(SalesHeader, Customer, Item, Item."Base Unit of Measure", 10, 100);
        ShipPart(SalesHeader, 4);
        InvoiceNo := PostedInvoiceOf(SalesHeader);

        // [WHEN] Five pieces, more than the first shipment, are credited
        Lines.Add(LineJson('Invoice', InvoiceNo, ItemLineNoOfInvoice(InvoiceNo), 5));
        CreateAndGet(SalesHeader, 'CreditMemo', Customer."No.", Lines);

        // [THEN] Half of the invoice is credited
        VerifyDraft(SalesHeader, Item."No.", 5, 5);
        PostReturn(SalesHeader, Net, InclVAT);
        Assert.AreEqual(850, Net, 'net');
        Assert.AreEqual(1062.5, InclVAT, 'including VAT');
    end;

    local procedure CreateCustomerAndItem(var Customer: Record Customer; var Item: Record Item; LotTracked: Boolean)
    var
        VATPostingSetup: Record "VAT Posting Setup";
        ItemJournalLine: Record "Item Journal Line";
        ReservationEntry: Record "Reservation Entry";
    begin
        LibraryERM.CreateVATPostingSetupWithAccounts(VATPostingSetup, VATPostingSetup."VAT Calculation Type"::"Normal VAT", 25);
        LibrarySales.CreateCustomer(Customer);
        Customer.Validate("VAT Bus. Posting Group", VATPostingSetup."VAT Bus. Posting Group");
        Customer.Modify(true);
        if LotTracked then
            LibraryItemTracking.CreateLotItem(Item)
        else
            LibraryInventory.CreateItem(Item);
        Item.Validate("VAT Prod. Posting Group", VATPostingSetup."VAT Prod. Posting Group");
        Item.Modify(true);
        LibraryInventory.CreateItemJournalLineInItemTemplate(ItemJournalLine, Item."No.", '', '', 1000);
        if LotTracked then
            LibraryItemTracking.CreateItemJournalLineItemTracking(ReservationEntry, ItemJournalLine, '', LotTok, 1000);
        LibraryInventory.PostItemJournalLine(ItemJournalLine."Journal Template Name", ItemJournalLine."Journal Batch Name");
    end;

    local procedure CreateDiscountedOrder(var SalesHeader: Record "Sales Header"; Customer: Record Customer; Item: Record Item; UnitOfMeasureCode: Code[10]; Qty: Decimal; InvoiceDiscount: Decimal)
    var
        SalesLine: Record "Sales Line";
    begin
        Clear(SalesHeader);
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Order, Customer."No.");
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, Item."No.", Qty);
        SalesLine.Validate("Unit of Measure Code", UnitOfMeasureCode);
        SalesLine.Validate("Unit Price", 200);
        SalesLine.Validate("Line Discount %", 10);
        if InvoiceDiscount <> 0 then
            SalesLine.Validate("Inv. Discount Amount", InvoiceDiscount);
        SalesLine.Modify(true);
    end;

    /// <summary>Ships Qty of the only line of the order, with the lot when the item is tracked.</summary>
    local procedure ShipPart(var SalesHeader: Record "Sales Header"; Qty: Decimal): Code[20]
    var
        SalesLine: Record "Sales Line";
    begin
        FindItemLine(SalesLine, SalesHeader);
        SalesLine.Validate("Qty. to Ship", Qty);
        SalesLine.Modify(true);
        AssignLot(SalesLine, Qty);
        exit(LibrarySales.PostSalesDocument(SalesHeader, true, false));
    end;

    /// <summary>Ships what is left of the order and invoices all of it.</summary>
    local procedure PostedInvoiceOf(var SalesHeader: Record "Sales Header"): Code[20]
    var
        SalesLine: Record "Sales Line";
    begin
        SalesHeader.Get(SalesHeader."Document Type", SalesHeader."No.");
        FindItemLine(SalesLine, SalesHeader);
        SalesLine.Validate("Qty. to Ship", SalesLine."Outstanding Quantity");
        SalesLine.Validate("Qty. to Invoice", SalesLine.Quantity);
        SalesLine.Modify(true);
        AssignLot(SalesLine, SalesLine."Outstanding Quantity");
        exit(LibrarySales.PostSalesDocument(SalesHeader, true, true));
    end;

    local procedure AssignLot(SalesLine: Record "Sales Line"; Qty: Decimal)
    var
        Item: Record Item;
        ReservationEntry: Record "Reservation Entry";
    begin
        Item.Get(SalesLine."No.");
        if Item."Item Tracking Code" <> '' then
            LibraryItemTracking.CreateSalesOrderItemTracking(ReservationEntry, SalesLine, '', LotTok, Qty);
    end;

    local procedure FindItemLine(var SalesLine: Record "Sales Line"; SalesHeader: Record "Sales Header")
    begin
        SalesLine.SetRange("Document Type", SalesHeader."Document Type");
        SalesLine.SetRange("Document No.", SalesHeader."No.");
        SalesLine.SetRange(Type, SalesLine.Type::Item);
        SalesLine.FindSet();
    end;

    local procedure RequestWithLines(DocumentType: Text; CustomerNo: Text; Lines: JsonArray) RequestJson: JsonObject
    begin
        RequestJson.Add('documentType', DocumentType);
        RequestJson.Add('customerNo', CustomerNo);
        RequestJson.Add('lines', Lines.Clone());
    end;

    local procedure CreateAndGet(var SalesHeader: Record "Sales Header"; DocumentType: Text; CustomerNo: Text; Lines: JsonArray)
    begin
        GetCreated(SalesHeader, DocumentType, Execute(RequestWithLines(DocumentType, CustomerNo, Lines)));
    end;

    local procedure GetCreated(var SalesHeader: Record "Sales Header"; DocumentType: Text; ResponseJson: JsonObject)
    var
        ResponseText: Text;
    begin
        ResponseJson.WriteTo(ResponseText);
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), ResponseText);
        if DocumentType = 'CreditMemo' then
            SalesHeader.Get(SalesHeader."Document Type"::"Credit Memo", ReadText(ResponseJson, 'documentNo'))
        else
            SalesHeader.Get(SalesHeader."Document Type"::"Return Order", ReadText(ResponseJson, 'documentNo'));
    end;

    local procedure VerifyDraft(SalesHeader: Record "Sales Header"; ItemNo: Code[20]; Qty: Decimal; QtyBase: Decimal)
    var
        SalesLine: Record "Sales Line";
    begin
        FindItemLine(SalesLine, SalesHeader);
        SalesLine.SetRange("No.", ItemNo);
        SalesLine.CalcSums(Quantity, "Quantity (Base)");
        Assert.AreEqual(Qty, SalesLine.Quantity, 'draft quantity');
        Assert.AreEqual(QtyBase, SalesLine."Quantity (Base)", 'draft base quantity');
    end;

    /// <summary>The link to the shipped entry is on the line, or on its item tracking when the item is tracked.</summary>
    local procedure VerifyCostLinks(SalesHeader: Record "Sales Header"; ItemNo: Code[20]; LotTracked: Boolean; Qty: Decimal)
    var
        SalesLine: Record "Sales Line";
        ReservationEntry: Record "Reservation Entry";
        LinkedQty: Decimal;
    begin
        FindItemLine(SalesLine, SalesHeader);
        repeat
            if LotTracked then begin
                ReservationEntry.SetSourceFilter(Database::"Sales Line", SalesLine."Document Type".AsInteger(), SalesLine."Document No.", SalesLine."Line No.", true);
                ReservationEntry.FindSet();
                repeat
                    Assert.AreEqual(LotTok, ReservationEntry."Lot No.", 'lot');
                    VerifyShipmentEntry(ReservationEntry."Appl.-from Item Entry", ItemNo);
                    LinkedQty += ReservationEntry."Quantity (Base)";
                until ReservationEntry.Next() = 0;
            end else begin
                VerifyShipmentEntry(SalesLine."Appl.-from Item Entry", ItemNo);
                LinkedQty += SalesLine."Quantity (Base)";
            end;
        until SalesLine.Next() = 0;
        Assert.AreEqual(Qty, LinkedQty, 'quantity with an exact cost link');
    end;

    local procedure VerifyShipmentEntry(EntryNo: Integer; ItemNo: Code[20])
    var
        ItemLedgerEntry: Record "Item Ledger Entry";
    begin
        ItemLedgerEntry.Get(EntryNo);
        Assert.AreEqual(ItemNo, ItemLedgerEntry."Item No.", 'item of the linked entry');
        Assert.IsTrue(ItemLedgerEntry."Document Type" = ItemLedgerEntry."Document Type"::"Sales Shipment", 'linked to a shipment');
    end;

    local procedure PostReturn(var SalesHeader: Record "Sales Header"; var Net: Decimal; var InclVAT: Decimal)
    var
        SalesCrMemoHeader: Record "Sales Cr.Memo Header";
    begin
        SalesCrMemoHeader.Get(LibrarySales.PostSalesDocument(SalesHeader, true, true));
        SalesCrMemoHeader.CalcFields(Amount, "Amount Including VAT");
        Net := SalesCrMemoHeader.Amount;
        InclVAT := SalesCrMemoHeader."Amount Including VAT";
    end;

    local procedure StockOf(ItemNo: Code[20]): Decimal
    var
        Item: Record Item;
    begin
        Item.Get(ItemNo);
        Item.CalcFields(Inventory);
        exit(Item.Inventory);
    end;

    local procedure AssertRefusal(RequestJson: JsonObject; ExpectedCode: Text)
    var
        ResponseJson: JsonObject;
        RequestText: Text;
    begin
        RequestJson.WriteTo(RequestText);
        ResponseJson := Execute(RequestJson);
        Assert.AreEqual(ExpectedCode, ReadText(ResponseJson, 'code'), 'code for ' + RequestText);
        Assert.AreNotEqual('', ReadText(ResponseJson, 'nextStep'), 'nextStep for ' + RequestText);
    end;

    /// <summary>The text of the first documented error (MissingParameter) in the current language.</summary>
    local procedure ErrorHelpText(): Text
    var
        Contract: Interface "Msg Contract ori";
        Errors: JsonArray;
        Token: JsonToken;
    begin
        Contract := "Message Type ori"::"Sales.ReturnOrder.CreateFromPosted";
        Contract.GetErrors(Errors);
        Errors.Get(0, Token);
        exit(ReadText(Token.AsObject(), 'fix'));
    end;

    local procedure ShipAndInvoice(CustomerNo: Code[20]; Qty: Decimal): Code[20]
    var
        SalesHeader: Record "Sales Header";
        SalesInvHeader: Record "Sales Invoice Header";
    begin
        CreateOrder(SalesHeader, CustomerNo, Qty);
        LibrarySales.PostSalesDocument(SalesHeader, true, true);
        SalesInvHeader.SetRange("Order No.", SalesHeader."No.");
        SalesInvHeader.FindFirst();
        exit(SalesInvHeader."No.");
    end;

    local procedure ShipOnly(CustomerNo: Code[20]; Qty: Decimal): Code[20]
    var
        SalesHeader: Record "Sales Header";
    begin
        CreateOrder(SalesHeader, CustomerNo, Qty);
        exit(LibrarySales.PostSalesDocument(SalesHeader, true, false));
    end;

    local procedure CreateOrder(var SalesHeader: Record "Sales Header"; CustomerNo: Code[20]; Qty: Decimal)
    var
        Item: Record Item;
        SalesLine: Record "Sales Line";
    begin
        LibraryInventory.CreateItem(Item);
        Item.Validate("Prevent Negative Inventory", Item."Prevent Negative Inventory"::No);
        Item.Modify(true);
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Order, CustomerNo);
        LibrarySales.CreateSalesLine(SalesLine, SalesHeader, SalesLine.Type::Item, Item."No.", Qty);
        SalesLine.Validate("Unit Price", 10);
        SalesLine.Modify(true);
    end;

    local procedure ItemLineNoOfInvoice(InvoiceNo: Code[20]): Integer
    var
        SalesInvLine: Record "Sales Invoice Line";
    begin
        SalesInvLine.SetRange("Document No.", InvoiceNo);
        SalesInvLine.SetRange(Type, SalesInvLine.Type::Item);
        SalesInvLine.FindFirst();
        exit(SalesInvLine."Line No.");
    end;

    local procedure ItemLineNoOfShipment(ShipmentNo: Code[20]): Integer
    var
        SalesShptLine: Record "Sales Shipment Line";
    begin
        SalesShptLine.SetRange("Document No.", ShipmentNo);
        SalesShptLine.SetRange(Type, SalesShptLine.Type::Item);
        SalesShptLine.FindFirst();
        exit(SalesShptLine."Line No.");
    end;

    local procedure CountDocuments(CustomerNo: Code[20]): Integer
    var
        SalesHeader: Record "Sales Header";
    begin
        SalesHeader.SetFilter("Document Type", '%1|%2', SalesHeader."Document Type"::"Return Order", SalesHeader."Document Type"::"Credit Memo");
        SalesHeader.SetRange("Sell-to Customer No.", CustomerNo);
        exit(SalesHeader.Count());
    end;

    local procedure LineJson(Source: Text; DocumentNo: Text; LineNo: Integer; Quantity: Decimal) Line: JsonObject
    begin
        Line.Add('source', Source);
        Line.Add('documentNo', DocumentNo);
        Line.Add('lineNo', LineNo);
        Line.Add('quantity', Quantity);
    end;

    local procedure LineWith(Source: Text; DocumentNo: Text; LineNo: Integer; Quantity: Decimal; ExtraKey: Text) Line: JsonObject
    begin
        Line := LineJson(Source, DocumentNo, LineNo, Quantity);
        Line.Add(ExtraKey, true);
    end;

    local procedure OneLine(Source: Text; DocumentNo: Text; LineNo: Integer; Quantity: Decimal) Lines: JsonArray
    begin
        Lines.Add(LineJson(Source, DocumentNo, LineNo, Quantity));
    end;

    local procedure NewRequest(DocumentType: Text; CustomerNo: Text; Source: Text; DocumentNo: Text; LineNo: Integer; Quantity: Decimal) RequestJson: JsonObject
    begin
        RequestJson.Add('documentType', DocumentType);
        RequestJson.Add('customerNo', CustomerNo);
        RequestJson.Add('lines', OneLine(Source, DocumentNo, LineNo, Quantity));
    end;

    local procedure NewRequestWithLine(CustomerNo: Text; Line: JsonObject) RequestJson: JsonObject
    var
        Lines: JsonArray;
    begin
        Lines.Add(Line);
        RequestJson.Add('documentType', 'ReturnOrder');
        RequestJson.Add('customerNo', CustomerNo);
        RequestJson.Add('lines', Lines);
    end;

    local procedure ExistingRequest(DocumentType: Text; TargetNo: Text; Source: Text; DocumentNo: Text; LineNo: Integer; Quantity: Decimal) RequestJson: JsonObject
    begin
        RequestJson.Add('documentType', DocumentType);
        RequestJson.Add('documentNo', TargetNo);
        RequestJson.Add('lines', OneLine(Source, DocumentNo, LineNo, Quantity));
    end;

    local procedure Execute(RequestJson: JsonObject) ResponseJson: JsonObject
    var
        Library: Codeunit "Inventory Test Library ori";
    begin
        // Exercise the write within the caller transaction; the process must honor Omit Commit.
        ResponseJson := Library.ExecuteType("Message Type ori"::"Sales.ReturnOrder.CreateFromPosted", '', RequestJson, true);
    end;

    local procedure ItemLineOf(Lines: JsonArray): JsonObject
    var
        Token: JsonToken;
        Line: JsonObject;
        Index: Integer;
    begin
        for Index := 0 to Lines.Count() - 1 do begin
            Lines.Get(Index, Token);
            Line := Token.AsObject();
            if ReadText(Line, 'type') = 'Item' then
                exit(Line);
        end;
        Error('The answer has no item line.');
    end;

    local procedure ReadText(ResponseJson: JsonObject; KeyName: Text): Text
    var
        Token: JsonToken;
    begin
        if ResponseJson.Get(KeyName, Token) and Token.IsValue() then
            exit(Token.AsValue().AsText());
        exit('');
    end;

    local procedure ReadBoolean(ResponseJson: JsonObject; KeyName: Text): Boolean
    var
        Token: JsonToken;
    begin
        if ResponseJson.Get(KeyName, Token) and Token.IsValue() then
            exit(Token.AsValue().AsBoolean());
        exit(false);
    end;

    local procedure ReadInteger(ResponseJson: JsonObject; KeyName: Text): Integer
    var
        Token: JsonToken;
    begin
        if ResponseJson.Get(KeyName, Token) and Token.IsValue() then
            exit(Token.AsValue().AsInteger());
        exit(-1);
    end;

    local procedure ReadArray(ResponseJson: JsonObject; KeyName: Text): JsonArray
    var
        Token: JsonToken;
    begin
        if ResponseJson.Get(KeyName, Token) and Token.IsArray() then
            exit(Token.AsArray());
    end;
}
