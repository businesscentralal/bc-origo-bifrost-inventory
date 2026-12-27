namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Assembly.Document;
using Microsoft.Inventory.Counting.Document;
using Microsoft.Inventory.Counting.Recording;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Journal;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Requisition;
using Microsoft.Inventory.Tracking;
using Microsoft.Inventory.Transfer;
using Microsoft.Manufacturing.StandardCost;
using Microsoft.Pricing.PriceList;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.History;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Document;
using Microsoft.Sales.History;
using Origo.Bifrost;
using Origo.Bifrost.Inventory;
using System.TestLibraries.Utilities;

/// <summary>
/// Refusal tests for the message types of release test package M11 (#351, #357). Each caller lacks one stated right,
/// runs the type and gets PermissionDenied without data. Company switches are on, so IsEnabled is false because of the right.
/// </summary>
codeunit 97922 "Inv. Type Refusal Tests"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        DomainSetup: Codeunit "Inventory Test Library ori";
        Assert: Codeunit "Library Assert";

    /// <summary>Inventory.PhysInventoryOrder.Create refuses a caller who reads the order header but cannot change it.</summary>
    [Test]
    procedure PhysInventoryOrderCreate_NoOrderHeaderWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::PhysInventory);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 PhysNoHdr');
        AssertReadOnly(Database::"Phys. Invt. Order Header");
        AssertReadWrite(Database::"Phys. Invt. Order Line");
        AssertReadWrite(Database::"Phys. Invt. Record Header");
        AssertReadWrite(Database::"Phys. Invt. Record Line");
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.PhysInventoryOrder.Create"));
    end;

    /// <summary>Inventory.PhysInventoryOrder.Finish refuses a caller who reads the order header but cannot change it.</summary>
    [Test]
    procedure PhysInventoryOrderFinish_NoOrderHeaderWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::PhysInventory);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 PhysNoHdr');
        AssertReadOnly(Database::"Phys. Invt. Order Header");
        AssertReadWrite(Database::"Phys. Invt. Order Line");
        AssertReadWrite(Database::"Phys. Invt. Record Header");
        AssertReadWrite(Database::"Phys. Invt. Record Line");
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.PhysInventoryOrder.Finish"));
    end;

    /// <summary>Inventory.PhysInventoryOrder.Post refuses a caller who lacks the item posting right BIFROST ItemPost ori.</summary>
    [Test]
    procedure PhysInventoryOrderPost_NoItemPost_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::PhysInventory);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 PhysAll');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        AssertReadWrite(Database::"Phys. Invt. Order Header");
        AssertReadWrite(Database::"Phys. Invt. Order Line");
        AssertReadWrite(Database::"Phys. Invt. Record Header");
        AssertReadWrite(Database::"Phys. Invt. Record Line");
        AssertReadWrite(Database::"Item Journal Line");
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.PhysInventoryOrder.Post"));
        AssertEnabledWith(LowerPermissions, 'BIFROST ItemPost ori', "Message Type ori"::"Inventory.PhysInventoryOrder.Post");
    end;

    /// <summary>Inventory.PlanningWorksheet.Calculate refuses a caller who reads Requisition Line but cannot change it.</summary>
    [Test]
    procedure PlanningWorksheetCalculate_NoRequisitionLineWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Planning);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Req');
        AssertReadOnly(Database::"Requisition Line");
        AssertRefused("Message Type ori"::"Inventory.PlanningWorksheet.Calculate");
    end;

    /// <summary>Inventory.PlanningWorksheet.CarryOut refuses a caller who reads Requisition Line but cannot change it.</summary>
    [Test]
    procedure PlanningWorksheetCarryOut_NoRequisitionLineWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Planning);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Req');
        AssertReadOnly(Database::"Requisition Line");
        AssertRefused("Message Type ori"::"Inventory.PlanningWorksheet.CarryOut");
    end;

    /// <summary>Inventory.Reservation.Cancel refuses a caller who reads Reservation Entry but cannot change it.</summary>
    [Test]
    procedure ReservationCancel_NoReservationEntryWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Reservations);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Reserv');
        AssertReadOnly(Database::"Reservation Entry");
        AssertRefused("Message Type ori"::"Inventory.Reservation.Cancel");
    end;

    /// <summary>Inventory.Reservation.Create refuses a caller who reads Reservation Entry but cannot change it.</summary>
    [Test]
    procedure ReservationCreate_NoReservationEntryWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Reservations);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Reserv');
        AssertReadOnly(Database::"Reservation Entry");
        AssertRefused("Message Type ori"::"Inventory.Reservation.Create");
    end;

    /// <summary>Inventory.Reservation.Get refuses a caller who cannot read Reservation Entry.</summary>
    [Test]
    procedure ReservationGet_NoReservationEntryRead_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Reservations);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        AssertNoRead(Database::"Reservation Entry");
        AssertRefused("Message Type ori"::"Inventory.Reservation.Get");
    end;

    /// <summary>Inventory.Revaluation.Post refuses a caller who lacks the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure RevaluationPost_NoInvPost_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Costing);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        AssertReadWrite(Database::"Item Journal Line");
        AssertReadOnly(Database::"Inv. Posting ori");
        AssertRefused("Message Type ori"::"Inventory.Revaluation.Post");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.Revaluation.Post");
    end;

    /// <summary>Inventory.Revaluation.PreviewPost refuses a caller who lacks the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure RevaluationPreviewPost_NoInvPost_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Costing);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Refuse Post');
        AssertReadWrite(Database::"Item Journal Line");
        AssertReadOnly(Database::"Inv. Posting ori");
        AssertRefused("Message Type ori"::"Inventory.Revaluation.PreviewPost");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.Revaluation.PreviewPost");
    end;

    /// <summary>Inventory.Revaluation.Calculate refuses a caller who cannot read Item Ledger Entry.</summary>
    [Test]
    procedure RevaluationCalculate_NoItemLedgerEntryRead_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Costing);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        AssertNoRead(Database::"Item Ledger Entry");
        AssertRefused("Message Type ori"::"Inventory.Revaluation.Calculate");
    end;

    /// <summary>Inventory.StandardCost.Suggest refuses a caller who reads Standard Cost Worksheet but cannot change it.</summary>
    [Test]
    procedure StandardCostSuggest_NoWorksheetWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::Costing);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 StdCost');
        AssertRead(Database::"Standard Cost Worksheet Name");
        AssertReadOnly(Database::"Standard Cost Worksheet");
        AssertRead(Database::"Item");
        AssertRead(Database::"Inventory Setup ori");
        AssertOwnRefusalLicensed("Message Type ori"::"Inventory.StandardCost.Suggest");
    end;

    /// <summary>Inventory.Tracking.Assign refuses a caller who reads Reservation Entry but cannot change it.</summary>
    [Test]
    procedure TrackingAssign_NoReservationEntryWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemTracking);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Reserv');
        AssertReadOnly(Database::"Reservation Entry");
        AssertReadWrite(Database::"Sales Line");
        AssertRefused("Message Type ori"::"Inventory.Tracking.Assign");
    end;

    /// <summary>Inventory.Tracking.Assign refuses a caller who can change Reservation Entry but none of the six source tables.</summary>
    [Test]
    procedure TrackingAssign_NoSourceLineWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemTracking);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Source');
        AssertReadWrite(Database::"Reservation Entry");
        AssertReadOnly(Database::"Sales Line");
        AssertReadOnly(Database::"Purchase Line");
        AssertReadOnly(Database::"Transfer Line");
        AssertReadOnly(Database::"Assembly Header");
        AssertReadOnly(Database::"Assembly Line");
        AssertReadOnly(Database::"Item Journal Line");
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.Tracking.Assign"));
    end;

    /// <summary>Inventory.Tracking.Delete refuses a caller who reads Reservation Entry but cannot change it.</summary>
    [Test]
    procedure TrackingDelete_NoReservationEntryWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemTracking);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Reserv');
        AssertReadOnly(Database::"Reservation Entry");
        AssertReadWrite(Database::"Sales Line");
        AssertRefused("Message Type ori"::"Inventory.Tracking.Delete");
    end;

    /// <summary>Inventory.Tracking.Delete refuses a caller who can change Reservation Entry but none of the six source tables.</summary>
    [Test]
    procedure TrackingDelete_NoSourceLineWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemTracking);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Source');
        AssertReadWrite(Database::"Reservation Entry");
        AssertReadOnly(Database::"Sales Line");
        AssertReadOnly(Database::"Purchase Line");
        AssertReadOnly(Database::"Transfer Line");
        AssertReadOnly(Database::"Assembly Header");
        AssertReadOnly(Database::"Assembly Line");
        AssertReadOnly(Database::"Item Journal Line");
        AssertNextStep(AssertRefused("Message Type ori"::"Inventory.Tracking.Delete"));
    end;

    /// <summary>Inventory.Tracking.Get refuses a caller who cannot read Reservation Entry.</summary>
    [Test]
    procedure TrackingGet_NoReservationEntryRead_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemTracking);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        AssertNoRead(Database::"Reservation Entry");
        AssertRefused("Message Type ori"::"Inventory.Tracking.Get");
    end;

    /// <summary>Inventory.TrackingAvailability.Get refuses a caller who cannot read Item Ledger Entry.</summary>
    [Test]
    procedure TrackingAvailabilityGet_NoItemLedgerEntryRead_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemTracking);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        AssertNoRead(Database::"Item Ledger Entry");
        AssertRefused("Message Type ori"::"Inventory.TrackingAvailability.Get");
    end;

    /// <summary>Inventory.TrackingInfo.Get refuses a caller who cannot read Item Ledger Entry.</summary>
    [Test]
    procedure TrackingInfoGet_NoItemLedgerEntryRead_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemTracking);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        AssertNoRead(Database::"Item Ledger Entry");
        AssertRefused("Message Type ori"::"Inventory.TrackingInfo.Get");
    end;

    /// <summary>Inventory.TransferOrder.Create refuses a caller who reads Transfer Header but cannot change it.</summary>
    [Test]
    procedure TransferOrderCreate_NoTransferHeaderWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::TransferOrders);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Transfer');
        AssertReadOnly(Database::"Transfer Header");
        AssertRefused("Message Type ori"::"Inventory.TransferOrder.Create");
    end;

    /// <summary>Inventory.TransferOrder.Release refuses a caller who reads Transfer Header but cannot change it.</summary>
    [Test]
    procedure TransferOrderRelease_NoTransferHeaderWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::TransferOrders);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Transfer');
        AssertReadOnly(Database::"Transfer Header");
        AssertRefused("Message Type ori"::"Inventory.TransferOrder.Release");
    end;

    /// <summary>Inventory.TransferOrder.Reopen refuses a caller who reads Transfer Header but cannot change it.</summary>
    [Test]
    procedure TransferOrderReopen_NoTransferHeaderWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::TransferOrders);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Transfer');
        AssertReadOnly(Database::"Transfer Header");
        AssertRefused("Message Type ori"::"Inventory.TransferOrder.Reopen");
    end;

    /// <summary>Inventory.TransferOrder.PreviewPost refuses a caller who cannot read Transfer Header.</summary>
    [Test]
    procedure TransferOrderPreviewPost_NoTransferHeaderRead_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::TransferOrders);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        AssertNoRead(Database::"Transfer Header");
        AssertRefused("Message Type ori"::"Inventory.TransferOrder.PreviewPost");
    end;

    /// <summary>Inventory.TransferOrder.Statistics refuses a caller who cannot read Transfer Header.</summary>
    [Test]
    procedure TransferOrderStatistics_NoTransferHeaderRead_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::TransferOrders);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        AssertNoRead(Database::"Transfer Header");
        AssertRefused("Message Type ori"::"Inventory.TransferOrder.Statistics");
    end;

    /// <summary>Inventory.TransferOrder.Ship refuses a caller who lacks the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure TransferOrderShip_NoInvPost_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::TransferOrders);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Posted');
        AssertReadOnly(Database::"Inv. Posting ori");
        AssertRefused("Message Type ori"::"Inventory.TransferOrder.Ship");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.TransferOrder.Ship");
    end;

    /// <summary>Inventory.TransferOrder.Receive refuses a caller who lacks the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure TransferOrderReceive_NoInvPost_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::TransferOrders);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Posted');
        AssertReadOnly(Database::"Inv. Posting ori");
        AssertRefused("Message Type ori"::"Inventory.TransferOrder.Receive");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.TransferOrder.Receive");
    end;

    /// <summary>Inventory.TransferOrder.Post refuses a caller who lacks the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure TransferOrderPost_NoInvPost_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::TransferOrders);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Posted');
        AssertReadOnly(Database::"Inv. Posting ori");
        AssertRefused("Message Type ori"::"Inventory.TransferOrder.Post");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.TransferOrder.Post");
    end;

    /// <summary>Inventory.Transfer.UndoShipment refuses a caller who can change Transfer Shipment Header but lacks the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure TransferUndoShipment_NoInvPost_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::TransferOrders);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Posted');
        AssertReadWrite(Database::"Transfer Shipment Header");
        AssertReadOnly(Database::"Inv. Posting ori");
        AssertRefused("Message Type ori"::"Inventory.Transfer.UndoShipment");
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Inventory.Transfer.UndoShipment");
    end;

    /// <summary>Inventory.Transfer.UndoReceipt refuses a caller who lacks the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure TransferUndoReceipt_NoInvPost_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Impl: Interface "Msg Interface ori";
        Request: JsonObject;
        Response: JsonObject;
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::TransferOrders);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Posted');
        AssertReadOnly(Database::"Inv. Posting ori");
        AssertRefused("Message Type ori"::"Inventory.Transfer.UndoReceipt");
        // The type is switched off for everybody, so a second call shows that the posting right was the only thing missing.
        LowerPermissions.AddPermissionSet('BIFROST InvPost ori');
        Response := DomainSetup.ExecuteType("Message Type ori"::"Inventory.Transfer.UndoReceipt", '', Request, false);
        Assert.AreEqual('MissingParameter', ReadText(Response, 'code'), 'With the posting right the call reaches the request check.');
        Impl := "Message Type ori"::"Inventory.Transfer.UndoReceipt";
        Assert.IsFalse(Impl.IsEnabled(), 'The compatibility type is never offered.');
    end;

    /// <summary>Price.List.Activate refuses a caller who reads Price List Header but cannot change it.</summary>
    [Test]
    procedure PriceListActivate_NoPriceListHeaderWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemPrice);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Price');
        AssertReadOnly(Database::"Price List Header");
        AssertReadWrite(Database::"Price List Line");
        AssertNextStep(AssertRefused("Message Type ori"::"Price.List.Activate"));
    end;

    /// <summary>Price.List.Set refuses a caller who reads Price List Header but cannot change it.</summary>
    [Test]
    procedure PriceListSet_NoPriceListHeaderWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::ItemPrice);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Price');
        AssertReadOnly(Database::"Price List Header");
        AssertReadWrite(Database::"Price List Line");
        AssertNextStep(AssertRefused("Message Type ori"::"Price.List.Set"));
    end;

    /// <summary>Purchase.PurchaseInvoice.GetReceiptLines refuses a caller who reads Purchase Line but cannot change it.</summary>
    [Test]
    procedure PurchasePurchaseInvoiceGetReceiptLines_NoPurchaseLineWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 PurchDoc');
        AssertReadWrite(Database::"Purchase Header");
        AssertReadOnly(Database::"Purchase Line");
        AssertRead(Database::"Purch. Rcpt. Header");
        AssertRead(Database::"Purch. Rcpt. Line");
        AssertNextStep(AssertRefused("Message Type ori"::"Purchase.PurchaseInvoice.GetReceiptLines"));
    end;

    /// <summary>Purchase.ReturnOrder.CreateFromPosted refuses a caller who reads Purchase Line but cannot change it.</summary>
    [Test]
    procedure PurchaseReturnOrderCreateFromPosted_NoPurchaseLineWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        PrepareDomain(LowerPermissions, "Inventory Domain ori"::PurchaseReturns);
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 PurchDoc');
        AssertReadWrite(Database::"Purchase Header");
        AssertReadOnly(Database::"Purchase Line");
        AssertRead(Database::"Inventory Setup ori");
        AssertRead(Database::"Purch. Rcpt. Header");
        AssertRead(Database::"Purch. Rcpt. Line");
        AssertRead(Database::"Purch. Inv. Header");
        AssertRead(Database::"Purch. Inv. Line");
        AssertRead(Database::"Item Ledger Entry");
        AssertRead(Database::"Vendor");
        AssertNextStep(AssertRefused("Message Type ori"::"Purchase.ReturnOrder.CreateFromPosted"));
    end;

    /// <summary>Purchase.Receipt.Undo refuses a caller who can change the posted document but lacks the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure PurchaseReceiptUndo_NoInvPost_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Posted');
        AssertReadWrite(Database::"Purch. Rcpt. Header");
        AssertReadWrite(Database::"Purch. Rcpt. Line");
        AssertReadOnly(Database::"Inv. Posting ori");
        AssertNextStep(AssertRefused("Message Type ori"::"Purchase.Receipt.Undo"));
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Purchase.Receipt.Undo");
    end;

    /// <summary>Sales.Shipment.Undo refuses a caller who can change the posted document but lacks the posting right BIFROST InvPost ori.</summary>
    [Test]
    procedure SalesShipmentUndo_NoInvPost_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Posted');
        AssertReadWrite(Database::"Sales Shipment Header");
        AssertReadWrite(Database::"Sales Shipment Line");
        AssertReadOnly(Database::"Inv. Posting ori");
        AssertNextStep(AssertRefused("Message Type ori"::"Sales.Shipment.Undo"));
        AssertEnabledWith(LowerPermissions, 'BIFROST InvPost ori', "Message Type ori"::"Sales.Shipment.Undo");
    end;

    /// <summary>Purchase.Requisition.Calculate refuses a caller who reads Requisition Line but cannot change it.</summary>
    [Test]
    procedure PurchaseRequisitionCalculate_NoRequisitionLineWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 Req');
        AssertReadOnly(Database::"Requisition Line");
        AssertOwnRefusalLicensed("Message Type ori"::"Purchase.Requisition.Calculate");
    end;

    /// <summary>Purchase.Requisition.CarryOut refuses a caller who reads Purchase Header but cannot change it.</summary>
    [Test]
    procedure PurchaseRequisitionCarryOut_NoPurchaseHeaderWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 CarryOut');
        AssertReadOnly(Database::"Purchase Header");
        AssertReadWrite(Database::"Requisition Line");
        AssertReadWrite(Database::"Purchase Line");
        AssertReadWrite(Database::"Transfer Header");
        AssertReadWrite(Database::"Transfer Line");
        AssertOwnRefusalLicensed("Message Type ori"::"Purchase.Requisition.CarryOut");
    end;

    /// <summary>Sales.ReturnOrder.CreateFromPosted refuses a caller who reads Sales Line but cannot change it.</summary>
    [Test]
    procedure SalesReturnOrderCreateFromPosted_NoSalesLineWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 SalesDoc');
        AssertReadOnly(Database::"Sales Line");
        AssertRead(Database::"Sales Invoice Line");
        AssertRead(Database::"Sales Shipment Line");
        AssertNextStep(AssertRefused("Message Type ori"::"Sales.ReturnOrder.CreateFromPosted"));
    end;

    /// <summary>Sales.SalesInvoice.GetShipmentLines refuses a caller who reads Sales Line but cannot change it.</summary>
    [Test]
    procedure SalesSalesInvoiceGetShipmentLines_NoSalesLineWrite_Refused()
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        LowerPermissions.SetOutsideO365Scope();
        LowerPermissions.PushPermissionSetWithoutDefaults('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Inv Ref2 Exec');
        LowerPermissions.AddPermissionSet('Inv Ref2 SalesDoc');
        AssertReadOnly(Database::"Sales Line");
        AssertRead(Database::"Sales Shipment Line");
        AssertNextStep(AssertRefused("Message Type ori"::"Sales.SalesInvoice.GetShipmentLines"));
    end;

    local procedure PrepareDomain(var LowerPermissions: Codeunit "Library - Lower Permissions"; Domain: Enum "Inventory Domain ori")
    var
        InventorySetup: Record "Inventory Setup ori";
    begin
        // The switch is turned on before the caller is lowered, because the lowered caller cannot change the setup.
        LowerPermissions.SetOutsideO365Scope();
        InventorySetup.InsertIfNotExists();
        case Domain of
            Domain::TransferOrders:
                InventorySetup."Transfer Orders" := true;
            Domain::Reservations:
                InventorySetup.Reservations := true;
            Domain::ItemTracking:
                InventorySetup."Item Tracking" := true;
            Domain::PhysInventory:
                InventorySetup."Phys. Inventory" := true;
            Domain::Costing:
                InventorySetup.Costing := true;
            Domain::ItemPrice:
                InventorySetup."Item Price" := true;
            Domain::PurchaseReturns:
                InventorySetup."Purchase Returns" := true;
            Domain::Planning:
                InventorySetup.Planning := true;
        end;
        InventorySetup.Modify(true);
        Assert.IsTrue(InventorySetup.IsDomainEnabled(Domain), 'The company switch is on.');
    end;

    local procedure AssertReadWrite(TableNo: Integer)
    var
        TableRef: RecordRef;
        HasReadTok: Label 'The caller has read on %1.', Comment = '%1 = table name', Locked = true;
        HasWriteTok: Label 'The caller has write on %1.', Comment = '%1 = table name', Locked = true;
    begin
        TableRef.Open(TableNo);
        Assert.IsTrue(TableRef.ReadPermission(), StrSubstNo(HasReadTok, TableRef.Name));
        Assert.IsTrue(TableRef.WritePermission(), StrSubstNo(HasWriteTok, TableRef.Name));
    end;

    local procedure AssertReadOnly(TableNo: Integer)
    var
        TableRef: RecordRef;
        HasReadTok: Label 'The caller has read on %1.', Comment = '%1 = table name', Locked = true;
        LacksWriteTok: Label 'The caller lacks write on %1.', Comment = '%1 = table name', Locked = true;
    begin
        TableRef.Open(TableNo);
        Assert.IsTrue(TableRef.ReadPermission(), StrSubstNo(HasReadTok, TableRef.Name));
        Assert.IsFalse(TableRef.WritePermission(), StrSubstNo(LacksWriteTok, TableRef.Name));
    end;

    local procedure AssertRead(TableNo: Integer)
    var
        TableRef: RecordRef;
        HasReadTok: Label 'The caller has read on %1.', Comment = '%1 = table name', Locked = true;
    begin
        TableRef.Open(TableNo);
        Assert.IsTrue(TableRef.ReadPermission(), StrSubstNo(HasReadTok, TableRef.Name));
    end;

    local procedure AssertNoRead(TableNo: Integer)
    var
        TableRef: RecordRef;
        LacksReadTok: Label 'The caller lacks read on %1.', Comment = '%1 = table name', Locked = true;
    begin
        TableRef.Open(TableNo);
        Assert.IsFalse(TableRef.ReadPermission(), StrSubstNo(LacksReadTok, TableRef.Name));
    end;

    local procedure AssertRefused(MessageType: Enum "Message Type ori") Response: JsonObject
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Interface "Msg Interface ori";
    begin
        Impl := MessageType;
        Assert.IsFalse(Impl.IsEnabled(), 'The type is not offered to a caller without the right.');
        TempArgument.Init();
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Insert(true);
        Impl.ExecuteBifrostTask(TempArgument);
        Response := TempArgument.GetResponseJson();
        AssertRefusalWithoutData(Response);
    end;

    local procedure AssertEnabledWith(var LowerPermissions: Codeunit "Library - Lower Permissions"; PostingSet: Code[20]; MessageType: Enum "Message Type ori")
    var
        Impl: Interface "Msg Interface ori";
    begin
        // Proves that the posting right was the only one missing.
        LowerPermissions.AddPermissionSet(PostingSet);
        Impl := MessageType;
        Assert.IsTrue(Impl.IsEnabled(), 'The type is offered when the posting right is added.');
    end;

    local procedure AssertRefusalWithoutData(Response: JsonObject)
    var
        StandardFields: List of [Text];
        FieldName: Text;
        Payload: Text;
    begin
        Response.WriteTo(Payload);
        Assert.AreEqual('Error', ReadText(Response, 'status'), Payload);
        Assert.AreEqual('PermissionDenied', ReadText(Response, 'code'), Payload);
        Assert.AreNotEqual('', ReadText(Response, 'error'), Payload);
        StandardFields.AddRange('status', 'code', 'error', 'parameter', 'received', 'expected', 'nextStep', 'hint');
        foreach FieldName in Response.Keys() do
            Assert.IsTrue(StandardFields.Contains(FieldName), 'The refusal has a field that is not a standard error field: ' + Payload);
    end;

    local procedure AssertNextStep(Response: JsonObject)
    begin
        Assert.AreNotEqual('', ReadText(Response, 'nextStep'), 'The refusal tells the caller what to do next.');
    end;

    local procedure ReadText(Response: JsonObject; FieldName: Text): Text
    var
        Token: JsonToken;
    begin
        if Response.Get(FieldName, Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure AssertOwnRefusalLicensed(MessageType: Enum "Message Type ori")
    var
        Impl: Interface "Msg Interface ori";
        Request: JsonObject;
        Response: JsonObject;
    begin
        // These types check the licence before the permission, so the call runs through the licensed test dispatch.
        Impl := MessageType;
        Assert.IsFalse(Impl.IsEnabled(), 'The type is not offered to a caller without the right.');
        Response := DomainSetup.ExecuteType(MessageType, '', Request, false);
        AssertRefusalWithoutData(Response);
        Assert.AreNotEqual('type', ReadText(Response, 'parameter'), 'The refusal comes from the type, not from the dispatcher.');
        AssertNextStep(Response);
    end;
}
