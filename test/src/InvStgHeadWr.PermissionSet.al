namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Transfer;

/// <summary>The write rights that a test caller of #416 lacks: another set excludes them.</summary>
permissionset 97955 "Inv Stg Head Wr"
{
    Assignable = false;
    Caption = 'Inventory staged header write', MaxLength = 30;
    Permissions =
        tabledata "Transfer Header" = IMD;
}
