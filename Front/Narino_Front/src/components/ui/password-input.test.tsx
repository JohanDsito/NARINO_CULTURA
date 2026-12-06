import { describe, expect, it } from 'vitest'
import { fireEvent, render, screen } from '@testing-library/react'

import { PasswordInput } from '@/components/ui/password-input'

describe('PasswordInput', () => {
  it('oculta la contraseña y el ojo la muestra y la vuelve a ocultar, como en la app', () => {
    render(
      <label>
        Contraseña
        <PasswordInput defaultValue="secreta" className="extra" />
      </label>,
    )
    const campo = screen.getByLabelText('Contraseña', { selector: 'input' })
    expect(campo).toHaveAttribute('type', 'password')
    expect(campo).toHaveClass('pr-12', 'extra')

    fireEvent.click(screen.getByRole('button', { name: 'Mostrar contraseña' }))
    expect(campo).toHaveAttribute('type', 'text')
    const ocultar = screen.getByRole('button', { name: 'Ocultar contraseña' })
    expect(ocultar).toHaveAttribute('aria-pressed', 'true')
    expect(ocultar).toHaveAttribute('title', 'Ocultar contraseña')

    fireEvent.click(ocultar)
    expect(campo).toHaveAttribute('type', 'password')
    expect(screen.getByRole('button', { name: 'Mostrar contraseña' })).toHaveAttribute('aria-pressed', 'false')
  })
})
