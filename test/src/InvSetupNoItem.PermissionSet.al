namespace Origo.Bifrost.Inventory.Test;

using Origo.Bifrost.Inventory;
using System.Security.AccessControl;
using System.TestLibraries.Security.AccessControl;

/// <summary>Test caller for #423 who opens Inventory Setup but cannot read Item.</summary>
permissionset 97932 "Inv Setup No Item"
{
    Assignable = true;
    Caption = 'Inventory setup no item read', MaxLength = 30;
    IncludedPermissionSets = "All Objects";
    Permissions = tabledata "Inventory Setup ori" = RIMD;
}
