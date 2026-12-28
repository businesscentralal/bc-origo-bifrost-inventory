namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost.Inventory;

/// <summary>#389: the data guards of this app. Excluded from the test user, so that only their inherent execute right is left.</summary>
permissionset 97930 "Inv Guard Excl Test"
{
    Assignable = false;
    Caption = 'Inventory data guard exclusion', Locked = true;
    Permissions =
        codeunit "Inventory Cost Data Guard ori" = X,
        codeunit "Inventory Setup Restrict ori" = X,
        codeunit "Item Attr. Data Restrict ori" = X,
        codeunit "Item Category Restrict ori" = X,
        codeunit "Item Charge Restrict ori" = X,
        codeunit "Item Ref. Restrict ori" = X,
        codeunit "Item Variant Restrict ori" = X,
        codeunit "Price List Restrict ori" = X,
        codeunit "Reservation WriteGuard ori" = X,
        codeunit "SKU Restrict ori" = X,
        codeunit "Tracking Data Restrict ori" = X;
}
