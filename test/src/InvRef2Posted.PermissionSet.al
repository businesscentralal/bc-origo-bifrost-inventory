namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Transfer;
using Microsoft.Purchases.History;
using Microsoft.Sales.History;
using Origo.Bifrost.Inventory;

/// <summary>Test caller rights for #351: posted docs, no posting.</summary>
permissionset 97934 "Inv Ref2 Posted"
{
    Assignable = true;
    Caption = 'Inventory posted docs, no post', MaxLength = 30;
    Permissions =
        tabledata "Sales Shipment Header" = RIMD,
        tabledata "Sales Shipment Line" = RIMD,
        tabledata "Purch. Rcpt. Header" = RIMD,
        tabledata "Purch. Rcpt. Line" = RIMD,
        tabledata "Transfer Shipment Header" = RIMD,
        tabledata "Inv. Posting ori" = R;
}
