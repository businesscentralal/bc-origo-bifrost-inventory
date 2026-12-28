namespace Origo.Bifrost.Inventory.Test;

using System.Environment.Configuration;

/// <summary>The right to the feature status that Microsoft's standard permission sets give every user (#392).</summary>
permissionset 97925 "Inv Feature Status"
{
    Assignable = true;
    Caption = 'Inventory feature status', MaxLength = 30;
    Permissions =
        tabledata "Feature Data Update Status" = Rimd;
}
