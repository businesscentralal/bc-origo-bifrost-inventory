namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Ledger;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.History;
using Microsoft.Purchases.Vendor;

/// <summary>Test caller rights for #351: read purchase line.</summary>
permissionset 97933 "Inv Ref2 PurchDoc"
{
    Assignable = true;
    Caption = 'Inventory read purchase line', MaxLength = 30;
    Permissions =
        tabledata "Purchase Header" = RIMD,
        tabledata "Purchase Line" = R,
        tabledata "Purch. Rcpt. Header" = R,
        tabledata "Purch. Rcpt. Line" = R,
        tabledata "Purch. Inv. Header" = R,
        tabledata "Purch. Inv. Line" = R,
        tabledata "Item Ledger Entry" = R,
        tabledata "Vendor" = R;
}
