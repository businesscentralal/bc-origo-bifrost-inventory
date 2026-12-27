namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Requisition;
using Microsoft.Inventory.Transfer;
using Microsoft.Purchases.Document;

/// <summary>Test caller rights for #351: no purchase header write.</summary>
permissionset 97924 "Inv Ref2 CarryOut"
{
    Assignable = true;
    Caption = 'Inventory no purchase header w', MaxLength = 30;
    Permissions =
        tabledata "Purchase Header" = R,
        tabledata "Purchase Line" = RIMD,
        tabledata "Requisition Line" = RIMD,
        tabledata "Transfer Header" = RIMD,
        tabledata "Transfer Line" = RIMD;
}
