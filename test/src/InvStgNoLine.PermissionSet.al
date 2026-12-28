namespace Origo.Bifrost.Inventory.Test;

using System.Security.AccessControl;

/// <summary>Test caller of #416: the native business user permissions without the writes of one transfer table.</summary>
permissionset 97954 "Inv Stg No Line"
{
    Assignable = true;
    Caption = 'Inventory staged no line', MaxLength = 30;
    IncludedPermissionSets = "D365 BUS FULL ACCESS";
    ExcludedPermissionSets = "Inv Stg Line Wr";
}
