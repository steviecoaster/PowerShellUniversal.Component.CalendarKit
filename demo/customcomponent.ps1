$themeParameters = @{ Name = '1984' }
$appParameters = @{
    Title = 'Calendar'
    Content = {
        $calendarParameters = @{ Id = 'calendar1'; DefaultView = 'week' }
        New-UDManagedCalendar @calendarParameters
    }
    Theme = Get-UDTheme @themeParameters
}
New-UDApp @appParameters