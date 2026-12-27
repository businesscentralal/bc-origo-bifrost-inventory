namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Sales.Document;
using Microsoft.Sales.History;

/// <summary>Test caller rights for #351: read sales line.</summary>
permissionset 97950 "Inv Ref2 SalesDoc"
{
    Assignable = true;
    Caption = 'Inventory read sales line', MaxLength = 30;
    Permissions =
        tabledata "Sales Line" = R,
        tabledata "Sales Shipment Line" = R,
        tabledata "Sales Invoice Line" = R;
}
