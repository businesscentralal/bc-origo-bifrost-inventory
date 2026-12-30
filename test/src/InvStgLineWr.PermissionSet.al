namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Transfer;

/// <summary>The write rights that a test caller of #416 lacks: another set excludes them.</summary>
permissionset 97953 "Inv Stg Line Wr"
{
    Assignable = false;
    Caption = 'Inventory staged line write', MaxLength = 30;
    Permissions =
        tabledata "Transfer Line" = IMD;
}
