namespace Origo.Bifrost.Inventory;

using Origo.Bifrost;

/// <summary>
/// Extends Foundation <c>BIFROST Read ori</c> with execute rights for the read-only Inventory message types and helpers.
/// Standard-table data for the item reference, availability, item charge, item category and order
/// tracking types comes from the caller's own Business Central permissions; IsEnabled and Execute check it.
/// </summary>
permissionsetextension 10076835 "BIFROST InvRead ori" extends "BIFROST Read ori"
{
    IncludedPermissionSets = "BIFROST InvAttrRead ori";

    Permissions =
        codeunit "Inventory App Status ori" = X,
        table "Inventory Valuation Buffer ori" = X,
        codeunit "Valuation Get Impl ori" = X,
        codeunit "Transfer Posting Setup ori" = X,
        codeunit "Price List Restrict ori" = X,
        page "Inventory Setup Wizard ori" = X,
        codeunit "Inventory Wizard Reg. ori" = X,
        codeunit "Inventory Wizard Mgt ori" = X,
        codeunit "Inventory Read Process ori" = X,
        tabledata "Inventory Setup ori" = R,
        codeunit "Cost To GL Test Impl ori" = X,
        codeunit "Item Appl. Get Impl ori" = X,
        codeunit "Item Attribute Get Impl ori" = X,
        codeunit "Item Attribute Resolve ori" = X,
        codeunit "Item Attr. Data Restrict ori" = X,
        codeunit "Inventory Registration ori" = X,
        codeunit "Inventory Install ori" = X,
        codeunit "Inventory Upgrade ori" = X,
        codeunit "Transfer Order Stats Impl ori" = X,
        codeunit "Asm. Order Statistics Impl ori" = X,
        codeunit "Inventory Contract Parts ori" = X,
        codeunit "Inventory Cost Read ori" = X,
        codeunit "Inventory Cost Data Guard ori" = X,
        codeunit "Cost Get Impl ori" = X,
        codeunit "Inventory Tracking Read ori" = X,
        codeunit "Tracking Get Impl ori" = X,
        codeunit "Tracking Avail. Get Impl ori" = X,
        codeunit "Tracking Info Get Impl ori" = X,
        codeunit "Inventory Domain Gate ori" = X,
        codeunit "Inventory Native Journal ori" = X,
        codeunit "Reclass Check Impl ori" = X,
        codeunit "Reclass Preview Impl ori" = X,
        codeunit "Phys. Inv. Check Impl ori" = X,
        codeunit "Phys. Inv. Preview Impl ori" = X,
        codeunit "Inv. Posting Gate ori" = X,
        codeunit "Item Ref. Resolve Impl ori" = X,
        codeunit "Item Ref. Restrict ori" = X,
        codeunit "Item Subst. Get Impl ori" = X,
        codeunit "Avail. By Period Impl ori" = X,
        codeunit "Avail. To Promise Impl ori" = X,
        codeunit "Aged Inventory Get Impl ori" = X,
        codeunit "Avail. By Event Impl ori" = X,
        codeunit "Asm. To Order Get Impl ori" = X,
        codeunit "Assembly BOM Get Impl ori" = X,
        codeunit "Item Charge Get Impl ori" = X,
        codeunit "Item Charge Restrict ori" = X,
        codeunit "Item Category Get Impl ori" = X,
        codeunit "Item Category Restrict ori" = X,
        codeunit "Item UoM Get Impl ori" = X,
        codeunit "Item Variant Get Impl ori" = X,
        codeunit "Item Variant Restrict ori" = X,
        codeunit "Order Tracking Get Impl ori" = X,
        codeunit "Order Tracking Transfer ori" = X,
        codeunit "Item Tracing Get Impl ori" = X,
        codeunit "SKU Get Impl ori" = X,
        codeunit "SKU Request ori" = X,
        codeunit "SKU Restrict ori" = X;
}
